create schema if not exists muster_private;
revoke all on schema muster_private from public;
grant usage on schema muster_private to anon, authenticated;

create table muster_private.mg_staff (
  member uuid primary key references auth.users(id) on delete cascade,
  role text not null check (role in ('owner','moderator'))
);
create table muster_private.mg_hidden (
  kind text not null check (kind in ('post','comment','event','event_comment','unit')),
  target uuid not null,
  primary key (kind,target)
);
create table muster_private.mg_reports (
  id uuid primary key default gen_random_uuid(),
  reporter uuid not null references auth.users(id) on delete cascade,
  kind text not null,
  target uuid not null,
  reason text not null check (char_length(trim(reason)) between 1 and 500),
  created_at timestamptz not null default now(),
  resolved_at timestamptz
);
create unique index mg_one_open_report on muster_private.mg_reports(reporter,kind,target) where resolved_at is null;
create index mg_open_reports on muster_private.mg_reports(created_at) where resolved_at is null;
create table muster_private.mg_moderation_log (
  id bigint generated always as identity primary key,
  actor uuid references auth.users(id) on delete set null,
  action text not null,
  kind text not null,
  target uuid not null,
  created_at timestamptz not null default now()
);
revoke all on muster_private.mg_staff, muster_private.mg_hidden, muster_private.mg_reports, muster_private.mg_moderation_log from public, anon, authenticated;

create function muster_private.mg_visible(item_kind text,item_id uuid)
returns boolean language sql stable security definer set search_path='' as $$
  select not exists(select 1 from muster_private.mg_hidden where kind=item_kind and target=item_id);
$$;
revoke all on function muster_private.mg_visible(text,uuid) from public;
grant execute on function muster_private.mg_visible(text,uuid) to anon,authenticated;

create policy "Hide moderated posts" on public.mg_posts as restrictive for select
  using (muster_private.mg_visible('post',id));
create policy "Hide moderated comments" on public.mg_comments as restrictive for select
  using (muster_private.mg_visible('comment',id) and muster_private.mg_visible('post',post_id));
create policy "Hide moderated events" on public.mg_events as restrictive for select
  using (muster_private.mg_visible('event',id));
create policy "Hide moderated event comments" on public.mg_event_comments as restrictive for select
  using (muster_private.mg_visible('event_comment',id) and muster_private.mg_visible('event',event_id));
create policy "Hide moderated units" on public.mg_units as restrictive for select
  using (muster_private.mg_visible('unit',id));

create function muster_private.mg_content(item_kind text,item_id uuid)
returns text language plpgsql stable set search_path='' as $$
begin
  case item_kind
    when 'post' then return (select body from public.mg_posts where id=item_id);
    when 'comment' then return (select body from public.mg_comments where id=item_id and deleted_at is null);
    when 'event' then return (select title || E'\n' || body from public.mg_events where id=item_id);
    when 'event_comment' then return (select body from public.mg_event_comments where id=item_id and deleted_at is null);
    when 'unit' then return (select name || E'\n' || description from public.mg_units where id=item_id);
    else return null;
  end case;
end;
$$;
revoke all on function muster_private.mg_content(text,uuid) from public,anon,authenticated;

create function muster_private.mg_mod_command(operation text,item_kind text,item_id uuid,note text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  actor uuid := auth.uid();
  staff_role text;
begin
  if actor is null then raise exception 'Sign in to continue' using errcode='42501'; end if;
  select role into staff_role from muster_private.mg_staff where member=actor;

  if operation='role' then return jsonb_build_object('role',staff_role); end if;
  if operation='report' then
    if item_kind not in ('post','comment','event','event_comment','unit')
       or not muster_private.mg_visible(item_kind,item_id)
       or muster_private.mg_content(item_kind,item_id) is null then
      raise exception 'Content unavailable';
    end if;
    insert into muster_private.mg_reports(reporter,kind,target,reason)
      values(actor,item_kind,item_id,btrim(note))
      on conflict (reporter,kind,target) where resolved_at is null do nothing;
    return jsonb_build_object('ok',true);
  end if;
  if staff_role is null then raise exception 'Moderation access required' using errcode='42501'; end if;

  if operation='dashboard' then
    return jsonb_build_object(
      'role',staff_role,
      'reports',coalesce((select jsonb_agg(to_jsonb(row_data) order by row_data.created_at)
        from (select r.id,r.kind,r.target,r.reason,r.created_at,
            left(muster_private.mg_content(r.kind,r.target),1500) as content
          from muster_private.mg_reports r where r.resolved_at is null order by r.created_at limit 100) row_data),'[]'::jsonb),
      'hidden',coalesce((select jsonb_agg(to_jsonb(row_data))
        from (select h.kind,h.target,left(muster_private.mg_content(h.kind,h.target),1500) as content
          from muster_private.mg_hidden h order by h.kind,h.target limit 100) row_data),'[]'::jsonb),
      'audit',coalesce((select jsonb_agg(to_jsonb(row_data) order by row_data.id desc)
        from (select l.id,l.action,l.kind,l.target,l.created_at,p.display_name as actor
          from muster_private.mg_moderation_log l left join public.mg_profiles p on p.owner=l.actor order by l.id desc limit 50) row_data),'[]'::jsonb),
      'moderators',case when staff_role='owner' then coalesce((select jsonb_agg(jsonb_build_object('id',s.member,'name',coalesce(p.display_name,'Member')))
        from muster_private.mg_staff s left join public.mg_profiles p on p.owner=s.member where s.role='moderator'),'[]'::jsonb) else '[]'::jsonb end
    );
  end if;
  if operation in ('grant','revoke') then
    if staff_role<>'owner' then raise exception 'Owner access required' using errcode='42501'; end if;
    if operation='grant' then
      if not exists(select 1 from public.mg_profiles where owner=item_id) then raise exception 'Member profile unavailable'; end if;
      insert into muster_private.mg_staff(member,role) values(item_id,'moderator') on conflict(member) do nothing;
    else
      delete from muster_private.mg_staff where member=item_id and role='moderator';
    end if;
    item_kind:='member';
  elsif operation='dismiss' then
    update muster_private.mg_reports set resolved_at=now() where id=item_id and resolved_at is null;
    item_kind:='report';
  elsif operation in ('hide','restore') and item_kind in ('post','comment','event','event_comment','unit') then
    if operation='hide' then
      if muster_private.mg_content(item_kind,item_id) is null then raise exception 'Content unavailable'; end if;
      insert into muster_private.mg_hidden(kind,target) values(item_kind,item_id) on conflict do nothing;
      update muster_private.mg_reports set resolved_at=now() where kind=item_kind and target=item_id and resolved_at is null;
    else
      delete from muster_private.mg_hidden where kind=item_kind and target=item_id;
    end if;
  else
    raise exception 'Unknown moderation action';
  end if;
  insert into muster_private.mg_moderation_log(actor,action,kind,target) values(actor,operation,item_kind,item_id);
  return jsonb_build_object('ok',true);
end;
$$;
revoke all on function muster_private.mg_mod_command(text,text,uuid,text) from public,anon;
grant execute on function muster_private.mg_mod_command(text,text,uuid,text) to authenticated;

create function public.mg_moderation(operation text,item_kind text default null,item_id uuid default null,note text default null)
returns jsonb language sql security invoker set search_path='' as $$
  select muster_private.mg_mod_command(operation,item_kind,item_id,note);
$$;
revoke all on function public.mg_moderation(text,text,uuid,text) from public,anon;
grant execute on function public.mg_moderation(text,text,uuid,text) to authenticated;
