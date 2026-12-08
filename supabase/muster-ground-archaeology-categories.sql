alter table public.mg_events
  drop constraint mg_events_era_check,
  add constraint mg_events_era_check check (era in ('French & Indian War','Revolutionary War','War of 1812','Civil War','World War II','Other')),
  add column archaeology_category text check (archaeology_category in ('Experimental Archaeology','Material Culture & Traditional Skills','Public Archaeology','Site & Artifact Interpretation'));

alter table public.mg_posts
  drop constraint mg_posts_era_check,
  add constraint mg_posts_era_check check (era in ('French & Indian War','Revolutionary War','War of 1812','Civil War','World War II','Other')),
  add column archaeology_category text check (archaeology_category in ('Experimental Archaeology','Material Culture & Traditional Skills','Public Archaeology','Site & Artifact Interpretation'));

alter table public.mg_units
  drop constraint mg_units_era_check,
  add constraint mg_units_era_check check (era in ('French & Indian War','Revolutionary War','War of 1812','Civil War','World War II','Other')),
  add column archaeology_category text check (archaeology_category in ('Experimental Archaeology','Material Culture & Traditional Skills','Public Archaeology','Site & Artifact Interpretation'));

-- The existing RLS policies limit event and unit updates to their owners.
grant update (archaeology_category) on public.mg_events to authenticated;
grant insert (archaeology_category), update (archaeology_category) on public.mg_units to authenticated;
