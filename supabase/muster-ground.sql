begin;

create table public.mg_events (
  id uuid primary key default gen_random_uuid(),
  owner uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name text not null check (char_length(trim(name)) between 1 and 80),
  era text not null check (era in ('Revolutionary War','War of 1812','Civil War','World War II','Other')),
  title text not null check (char_length(trim(title)) between 1 and 100),
  date date not null,
  place text not null check (char_length(trim(place)) between 1 and 120),
  body text not null check (char_length(trim(body)) between 1 and 2000)
);

create table public.mg_posts (
  id uuid primary key default gen_random_uuid(),
  owner uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name text not null check (char_length(trim(name)) between 1 and 80),
  era text not null check (era in ('Revolutionary War','War of 1812','Civil War','World War II','Other')),
  body text not null check (char_length(trim(body)) between 1 and 2000),
  photo text check (char_length(photo) <= 1333370 and photo ~ '^data:image/(jpeg|png|webp);base64,[A-Za-z0-9+/=]+$'),
  created_at timestamptz not null default now()
);

create table public.mg_comments (
  id uuid primary key default gen_random_uuid(),
  owner uuid not null default auth.uid() references auth.users(id) on delete cascade,
  post_id uuid not null references public.mg_posts(id) on delete cascade,
  name text not null check (char_length(trim(name)) between 1 and 80),
  body text not null check (char_length(trim(body)) between 1 and 500),
  created_at timestamptz not null default now()
);

create table public.mg_reactions (
  owner uuid not null default auth.uid() references auth.users(id) on delete cascade,
  kind text not null check (kind in ('going','saved','likes')),
  target_id uuid not null,
  primary key (owner,kind,target_id)
);

alter table public.mg_events enable row level security;
alter table public.mg_posts enable row level security;
alter table public.mg_comments enable row level security;
alter table public.mg_reactions enable row level security;

revoke all on public.mg_events, public.mg_posts, public.mg_comments, public.mg_reactions from anon, authenticated;
grant select on public.mg_events, public.mg_posts, public.mg_comments to anon, authenticated;
grant insert on public.mg_events, public.mg_posts, public.mg_comments to authenticated;
grant update (name, era, title, date, place, body) on public.mg_events to authenticated;
grant select, insert, delete on public.mg_reactions to authenticated;

create policy "Read events" on public.mg_events for select using (true);
create policy "Create own events" on public.mg_events for insert to authenticated with check ((select auth.uid())=owner);
create policy "Edit own events" on public.mg_events for update to authenticated using ((select auth.uid())=owner) with check ((select auth.uid())=owner);
create policy "Read posts" on public.mg_posts for select using (true);
create policy "Create own posts" on public.mg_posts for insert to authenticated with check ((select auth.uid())=owner);
create policy "Read comments" on public.mg_comments for select using (true);
create policy "Create own comments" on public.mg_comments for insert to authenticated with check ((select auth.uid())=owner);
create policy "Read own reactions" on public.mg_reactions for select to authenticated using ((select auth.uid())=owner);
create policy "Create own reactions" on public.mg_reactions for insert to authenticated with check (
  (select auth.uid())=owner and (
    (kind='likes' and exists (select 1 from public.mg_posts where id=target_id))
    or (kind in ('going','saved') and exists (select 1 from public.mg_events where id=target_id))
  )
);
create policy "Remove own reactions" on public.mg_reactions for delete to authenticated using ((select auth.uid())=owner);

commit;
