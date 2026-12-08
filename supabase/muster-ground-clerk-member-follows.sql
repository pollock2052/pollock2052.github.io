-- Official follows are editorial relationships, separate from private member follows.
create table public.mg_clerk_following (
  followed uuid primary key references auth.users(id) on delete cascade
);
alter table public.mg_clerk_following enable row level security;
revoke all on public.mg_clerk_following from public,anon,authenticated;
grant select on public.mg_clerk_following to anon,authenticated;
create policy "Read Clerk follows for public profiles" on public.mg_clerk_following for select
  using (exists(select 1 from public.mg_profiles p where p.owner=followed));
