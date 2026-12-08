create table public.mg_units (
  id uuid primary key default gen_random_uuid(),
  owner uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name text not null check (char_length(trim(name)) between 1 and 100),
  era text not null check (era in ('Revolutionary War','War of 1812','Civil War','World War II','Other')),
  region text not null check (char_length(trim(region)) between 1 and 100),
  description text not null default '' check (char_length(description) <= 1800),
  recruiting boolean not null default false,
  photo text check (char_length(photo) <= 345000 and photo ~ '^data:image/(jpeg|png|webp);base64,[A-Za-z0-9+/=]+$')
);
alter table public.mg_units enable row level security;
revoke all on public.mg_units from anon, authenticated;
grant select on public.mg_units to anon, authenticated;
grant insert (name,era,region,description,recruiting,photo),
      update (name,era,region,description,recruiting,photo) on public.mg_units to authenticated;
create policy "Read public units" on public.mg_units for select using (true);
create policy "Create own units" on public.mg_units for insert to authenticated with check ((select auth.uid()) = owner);
create policy "Edit own units" on public.mg_units for update to authenticated
  using ((select auth.uid()) = owner) with check ((select auth.uid()) = owner);
create index mg_units_owner on public.mg_units(owner);

create table public.mg_unit_follows (
  owner uuid not null default auth.uid() references auth.users(id) on delete cascade,
  unit_id uuid not null references public.mg_units(id) on delete cascade,
  primary key(owner,unit_id)
);
alter table public.mg_unit_follows enable row level security;
revoke all on public.mg_unit_follows from anon, authenticated;
grant select,delete on public.mg_unit_follows to authenticated;
grant insert (unit_id) on public.mg_unit_follows to authenticated;
create policy "Read own unit follows" on public.mg_unit_follows for select to authenticated using ((select auth.uid()) = owner);
create policy "Follow a unit" on public.mg_unit_follows for insert to authenticated with check ((select auth.uid()) = owner);
create policy "Unfollow a unit" on public.mg_unit_follows for delete to authenticated using ((select auth.uid()) = owner);
create index mg_unit_follows_unit on public.mg_unit_follows(unit_id);

alter table public.mg_events add column unit_id uuid references public.mg_units(id) on delete set null;
create index mg_events_unit_date on public.mg_events(unit_id,date) where unit_id is not null;
-- The existing "Edit own events" policy requires auth.uid() = owner.
-- These restrictive policies additionally require the same member to own the selected unit.
grant update (unit_id) on public.mg_events to authenticated;
create policy "Only organizers link events to units" on public.mg_events
  as restrictive for insert to authenticated
  with check (unit_id is null or exists (select 1 from public.mg_units u where u.id = unit_id and u.owner = (select auth.uid())));
create policy "Only organizers change event unit links" on public.mg_events
  as restrictive for update to authenticated
  with check (unit_id is null or exists (select 1 from public.mg_units u where u.id = unit_id and u.owner = (select auth.uid())));
