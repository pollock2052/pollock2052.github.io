create table public.mg_profiles (
  owner uuid primary key default auth.uid() references auth.users(id) on delete cascade,
  display_name text not null check (char_length(trim(display_name)) between 1 and 80),
  location text not null default '' check (char_length(location) <= 80),
  unit text not null default '' check (char_length(unit) <= 100),
  bio text not null default '' check (char_length(bio) <= 500),
  avatar text check (char_length(avatar) <= 140000 and avatar ~ '^data:image/(jpeg|png|webp);base64,[A-Za-z0-9+/=]+$')
);

alter table public.mg_profiles enable row level security;
revoke all on public.mg_profiles from anon, authenticated;
grant select on public.mg_profiles to anon, authenticated;
grant insert (display_name, location, unit, bio, avatar) on public.mg_profiles to authenticated;
grant update (display_name, location, unit, bio, avatar) on public.mg_profiles to authenticated;
grant delete on public.mg_profiles to authenticated;

create policy "Read public profiles" on public.mg_profiles for select using (true);
create policy "Create own profile" on public.mg_profiles for insert to authenticated with check ((select auth.uid()) = owner);
create policy "Edit own profile" on public.mg_profiles for update to authenticated using ((select auth.uid()) = owner) with check ((select auth.uid()) = owner);
create policy "Remove own profile" on public.mg_profiles for delete to authenticated using ((select auth.uid()) = owner);
