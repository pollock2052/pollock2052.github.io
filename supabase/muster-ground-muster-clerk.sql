-- The Muster Clerk represents site-published content, without an auth account.
-- Publish official posts with owner=NULL and name='The Muster Clerk'.
-- Publish official events with owner=NULL, keeping name as the actual event host.
-- Existing member write policies still require auth.uid()=owner.
alter table public.mg_posts
  alter column owner drop not null,
  add constraint mg_posts_editorial_author check (owner is not null or name='The Muster Clerk');

create or replace function muster_private.mg_award_profile_achievements()
returns trigger language plpgsql security definer set search_path='' as $$
begin
  if tg_table_name='mg_posts' then
    if new.owner is null then return new; end if;
    insert into public.mg_profile_achievements(owner,achievement)
      values(new.owner,'first_post') on conflict do nothing;
    if new.photo is not null then
      insert into public.mg_profile_achievements(owner,achievement)
        values(new.owner,'posted_photo') on conflict do nothing;
    end if;
  elsif tg_table_name='mg_profiles' then
    if nullif(btrim(new.bio),'') is not null then
      insert into public.mg_profile_achievements(owner,achievement)
        values(new.owner,'completed_biography') on conflict do nothing;
    end if;
  elsif tg_table_name='mg_member_follows' then
    insert into public.mg_profile_achievements(owner,achievement)
      values(new.followed,'first_follower') on conflict do nothing;
  end if;
  return new;
end;
$$;

create table public.mg_clerk_follows (
  owner uuid primary key default auth.uid() references auth.users(id) on delete cascade
);
alter table public.mg_clerk_follows enable row level security;
revoke all on public.mg_clerk_follows from public,anon,authenticated;
grant select,insert,delete on public.mg_clerk_follows to authenticated;
create policy "Read own Clerk follow" on public.mg_clerk_follows for select to authenticated
  using ((select auth.uid())=owner);
create policy "Follow the Clerk" on public.mg_clerk_follows for insert to authenticated
  with check ((select auth.uid())=owner);
create policy "Unfollow the Clerk" on public.mg_clerk_follows for delete to authenticated
  using ((select auth.uid())=owner);
