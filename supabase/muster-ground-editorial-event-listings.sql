-- Editorial listings have no member owner. The existing INSERT and UPDATE
-- policies require auth.uid() = owner, so members still cannot publish,
-- claim, edit, or delete ownerless listings through the public client.
alter table public.mg_events alter column owner drop not null;
