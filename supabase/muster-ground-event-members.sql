alter table public.mg_reactions
  add column attendee_name text
    check (attendee_name is null or (kind = 'going' and char_length(trim(attendee_name)) between 1 and 80));

create policy "Event organizers read their RSVPs"
  on public.mg_reactions for select to authenticated
  using (
    kind = 'going' and exists (
      select 1 from public.mg_events
      where id = target_id and owner = (select auth.uid())
    )
  );

create index mg_event_rsvp_lookup
  on public.mg_reactions (target_id, owner) where kind = 'going';

grant delete on public.mg_posts to authenticated;
create policy "Authors delete own posts"
  on public.mg_posts for delete to authenticated
  using ((select auth.uid()) = owner);
