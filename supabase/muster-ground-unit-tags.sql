create table public.mg_unit_tags (
  owner uuid not null default auth.uid() references auth.users(id) on delete cascade,
  unit_id uuid not null references public.mg_units(id) on delete cascade,
  primary key (owner,unit_id)
);

alter table public.mg_unit_tags enable row level security;
revoke all on public.mg_unit_tags from anon, authenticated;
grant select on public.mg_unit_tags to anon, authenticated;
grant insert (unit_id) on public.mg_unit_tags to authenticated;
grant delete on public.mg_unit_tags to authenticated;
create policy "Read public unit tags" on public.mg_unit_tags for select using (true);
create policy "Add own unit tags" on public.mg_unit_tags for insert to authenticated
  with check ((select auth.uid()) = owner);
create policy "Remove own unit tags" on public.mg_unit_tags for delete to authenticated
  using ((select auth.uid()) = owner);
create index mg_unit_tags_unit on public.mg_unit_tags(unit_id);

grant delete on public.mg_units to authenticated;
create policy "Organizers delete own units" on public.mg_units for delete to authenticated
  using ((select auth.uid()) = owner);
