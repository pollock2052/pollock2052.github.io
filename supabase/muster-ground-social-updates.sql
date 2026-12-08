alter table public.mg_reposts add column note text check (char_length(note) <= 500);
grant insert (note) on public.mg_reposts to authenticated;
create index mg_reposts_recent on public.mg_reposts (created_at desc);

create table public.mg_notifications (
  id uuid primary key default gen_random_uuid(),
  recipient uuid not null references auth.users(id) on delete cascade,
  actor uuid not null references auth.users(id) on delete cascade,
  kind text not null check (kind in ('follow','like','reply','repost','comment')),
  post_id uuid references public.mg_posts(id) on delete cascade,
  event_id uuid references public.mg_events(id) on delete cascade,
  source_id uuid not null,
  created_at timestamptz not null default now(),
  read_at timestamptz,
  unique (recipient,actor,kind,source_id)
);
create index mg_notifications_inbox on public.mg_notifications (recipient,created_at desc);
alter table public.mg_notifications enable row level security;
revoke all on public.mg_notifications from public,anon,authenticated;
grant select,update (read_at) on public.mg_notifications to authenticated;

create policy "Read own visible notifications" on public.mg_notifications for select to authenticated
  using (recipient=(select auth.uid())
    and (post_id is null or exists(select 1 from public.mg_posts p where p.id=mg_notifications.post_id))
    and (event_id is null or exists(select 1 from public.mg_events e where e.id=mg_notifications.event_id))
    and (kind not in ('reply','comment') or
      exists(select 1 from public.mg_comments c where c.id=source_id and c.deleted_at is null)
      or exists(select 1 from public.mg_event_comments c where c.id=source_id and c.deleted_at is null)));
create policy "Mark own notifications read" on public.mg_notifications for update to authenticated
  using (recipient=(select auth.uid())) with check (recipient=(select auth.uid()));

create function muster_private.mg_notify() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  recipient_id uuid;
  post_key uuid;
  event_key uuid;
  source_key uuid;
  action text;
begin
  case tg_table_name
    when 'mg_member_follows' then
      recipient_id := new.followed;
      source_key := new.followed;
      action := 'follow';
    when 'mg_reactions' then
      if new.kind <> 'likes' then return new; end if;
      post_key := new.target_id;
      source_key := post_key;
      action := 'like';
    when 'mg_reposts' then
      post_key := new.post_id;
      event_key := new.event_id;
      source_key := coalesce(post_key,event_key);
      action := 'repost';
    when 'mg_comments' then
      post_key := new.post_id;
      source_key := new.id;
      action := 'comment';
      if new.parent_id is not null then
        select owner into recipient_id from public.mg_comments where id=new.parent_id and deleted_at is null;
        action := 'reply';
      end if;
    when 'mg_event_comments' then
      event_key := new.event_id;
      source_key := new.id;
      action := 'comment';
      if new.parent_id is not null then
        select owner into recipient_id from public.mg_event_comments where id=new.parent_id and deleted_at is null;
        action := 'reply';
      end if;
  end case;
  if recipient_id is null and action <> 'reply' then
    if post_key is not null then select owner into recipient_id from public.mg_posts where id=post_key;
    elsif event_key is not null then select owner into recipient_id from public.mg_events where id=event_key;
    end if;
  end if;
  if recipient_id is not null and recipient_id <> new.owner then
    insert into public.mg_notifications (recipient,actor,kind,post_id,event_id,source_id)
      values (recipient_id,new.owner,action,post_key,event_key,source_key)
      on conflict (recipient,actor,kind,source_id) do nothing;
  end if;
  return new;
end;
$$;
revoke all on function muster_private.mg_notify() from public,anon,authenticated;
create trigger mg_notify_follow after insert on public.mg_member_follows for each row execute function muster_private.mg_notify();
create trigger mg_notify_like after insert on public.mg_reactions for each row execute function muster_private.mg_notify();
create trigger mg_notify_post_comment after insert on public.mg_comments for each row execute function muster_private.mg_notify();
create trigger mg_notify_event_comment after insert on public.mg_event_comments for each row execute function muster_private.mg_notify();
create trigger mg_notify_repost after insert on public.mg_reposts for each row execute function muster_private.mg_notify();
