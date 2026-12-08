alter table public.mg_events
  add column end_date date check (end_date >= date),
  add column source_url text check (char_length(source_url) <= 2048 and source_url ~ '^https://');

-- Existing RLS policy "Edit own events" requires auth.uid() = owner
-- both before and after every UPDATE, including edits to the new end date.
grant update (end_date) on public.mg_events to authenticated;
create index mg_events_start_date on public.mg_events(date,id);
create index mg_events_end_date on public.mg_events(end_date) where end_date is not null;
