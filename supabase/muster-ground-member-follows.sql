create table public.mg_member_follows (
  owner uuid not null default auth.uid() references auth.users(id) on delete cascade,
  followed uuid not null references auth.users(id) on delete cascade,
  primary key (owner,followed),
  check (owner <> followed)
);
alter table public.mg_member_follows enable row level security;
revoke all on public.mg_member_follows from public,anon,authenticated;
grant select,delete on public.mg_member_follows to authenticated;
grant insert(followed) on public.mg_member_follows to authenticated;
create policy "Read own member follows" on public.mg_member_follows for select to authenticated
  using ((select auth.uid())=owner);
create policy "Follow another member" on public.mg_member_follows for insert to authenticated
  with check ((select auth.uid())=owner);
create policy "Remove own member follows" on public.mg_member_follows for delete to authenticated
  using ((select auth.uid())=owner);
create index mg_member_follows_target on public.mg_member_follows(followed);
create index mg_posts_owner_recent on public.mg_posts(owner,created_at desc);
