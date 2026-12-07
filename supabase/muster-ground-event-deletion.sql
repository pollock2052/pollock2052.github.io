grant delete on public.mg_events to authenticated;
create policy "Organizers delete their events" on public.mg_events
  for delete to authenticated using ((select auth.uid()) = owner);

alter table public.mg_reactions
  add column event_target_id uuid generated always as (
    case when kind in ('going','saved') then target_id end
  ) stored references public.mg_events(id) on delete cascade;

create index mg_reactions_event_target_lookup on public.mg_reactions(event_target_id)
  where event_target_id is not null;

drop policy "Event organizers read their RSVPs" on public.mg_reactions;
create policy "New event responses are interest only" on public.mg_reactions
  as restrictive for insert to authenticated
  with check (kind <> 'going' or rsvp_status is not distinct from 'interested');
create policy "Updated event responses are interest only" on public.mg_reactions
  as restrictive for update to authenticated
  with check (kind <> 'going' or rsvp_status is not distinct from 'interested');
