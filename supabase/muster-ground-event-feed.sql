alter table public.mg_events
  add column created_at timestamptz,
  add column photo text check (char_length(photo) <= 1333370 and photo ~ '^data:image/(jpeg|png|webp);base64,[A-Za-z0-9+/=]+$');
alter table public.mg_events alter column created_at set default now();
grant update (photo) on public.mg_events to authenticated;
create index mg_events_recent on public.mg_events (created_at desc nulls last);

alter table public.mg_reactions
  add column rsvp_status text check (rsvp_status is null or (kind = 'going' and rsvp_status in ('going','interested')));
grant update (attendee_name,rsvp_status) on public.mg_reactions to authenticated;
create policy "Change own event response" on public.mg_reactions for update to authenticated
  using (kind = 'going' and (select auth.uid()) = owner)
  with check (kind = 'going' and (select auth.uid()) = owner);
alter policy "Event organizers read their RSVPs" on public.mg_reactions
  using (kind = 'going' and coalesce(rsvp_status,'going') = 'going' and exists (
    select 1 from public.mg_events where id = target_id and owner = (select auth.uid())
  ));

create function public.mg_set_event_response(event_id uuid, response text, display_name text)
returns void language sql security invoker set search_path = '' as $$
  insert into public.mg_reactions (owner,kind,target_id,rsvp_status,attendee_name)
  values ((select auth.uid()),'going',event_id,response,display_name)
  on conflict (owner,kind,target_id) do update
  set rsvp_status = excluded.rsvp_status, attendee_name = excluded.attendee_name;
$$;
revoke execute on function public.mg_set_event_response(uuid,text,text) from public, anon;
grant execute on function public.mg_set_event_response(uuid,text,text) to authenticated;

create table public.mg_event_comments (
  id uuid primary key default gen_random_uuid(),
  owner uuid not null default auth.uid() references auth.users(id) on delete cascade,
  event_id uuid not null references public.mg_events(id) on delete cascade,
  parent_id uuid,
  name text not null check (char_length(trim(name)) between 1 and 80),
  body text not null check (char_length(trim(body)) between 1 and 500),
  created_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (id,event_id),
  foreign key (parent_id,event_id) references public.mg_event_comments(id,event_id) on delete cascade,
  check (parent_id is distinct from id)
);
create index mg_event_comments_thread_lookup on public.mg_event_comments (event_id, parent_id, created_at);
alter table public.mg_event_comments enable row level security;
revoke all on public.mg_event_comments from anon, authenticated;
grant select on public.mg_event_comments to anon, authenticated;
grant insert (owner,event_id,parent_id,name,body) on public.mg_event_comments to authenticated;
grant update (deleted_at) on public.mg_event_comments to authenticated;
create policy "Read event discussion" on public.mg_event_comments for select using (true);
create policy "Write own event comments" on public.mg_event_comments for insert to authenticated with check ((select auth.uid()) = owner);
create policy "Authors remove own event comments" on public.mg_event_comments for update to authenticated
  using ((select auth.uid()) = owner and deleted_at is null)
  with check ((select auth.uid()) = owner and deleted_at is not null);
create trigger mg_redact_deleted_event_comment
  before update of deleted_at on public.mg_event_comments
  for each row execute function public.mg_redact_deleted_comment();
