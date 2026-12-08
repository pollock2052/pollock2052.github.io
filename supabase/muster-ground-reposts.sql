-- Keep references to original content so its audience and moderation rules
-- continue to apply after it is shared.
create table public.mg_reposts (
  id uuid primary key default gen_random_uuid(),
  owner uuid not null default auth.uid() references auth.users(id) on delete cascade,
  post_id uuid references public.mg_posts(id) on delete cascade,
  event_id uuid references public.mg_events(id) on delete cascade,
  created_at timestamptz not null default now(),
  check (num_nonnulls(post_id,event_id)=1),
  unique (owner,post_id),
  unique (owner,event_id)
);
create index mg_reposts_owner_recent on public.mg_reposts(owner,created_at desc);
create index mg_reposts_post on public.mg_reposts(post_id) where post_id is not null;
create index mg_reposts_event on public.mg_reposts(event_id) where event_id is not null;
alter table public.mg_reposts enable row level security;
revoke all on public.mg_reposts from public,anon,authenticated;
grant select on public.mg_reposts to anon,authenticated;
grant insert (post_id,event_id), delete on public.mg_reposts to authenticated;

create policy "Read reposts within both audiences" on public.mg_reposts for select
  using (
    muster_private.mg_can_view_member(owner)
    and (
      exists(select 1 from public.mg_posts p where p.id=post_id)
      or exists(select 1 from public.mg_events e where e.id=event_id)
    )
  );
create policy "Repost content you can see" on public.mg_reposts for insert to authenticated
  with check (
    owner=(select auth.uid())
    and (
      exists(select 1 from public.mg_posts p where p.id=post_id)
      or exists(select 1 from public.mg_events e where e.id=event_id)
    )
  );
create policy "Remove your own reposts" on public.mg_reposts for delete to authenticated
  using (owner=(select auth.uid()));
