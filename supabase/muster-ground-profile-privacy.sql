alter table public.mg_profiles
  add column visibility text not null default 'public' check (visibility in ('public','mutual')),
  add column banner text check (
    char_length(banner)<=345000 and banner ~ '^data:image/(jpeg|png|webp);base64,[A-Za-z0-9+/=]+$'
  );
alter table public.mg_posts
  add column visibility text not null default 'public' check (visibility in ('public','followers','mutual'));

-- Existing profile WRITE policies require auth.uid()=owner.
grant insert (visibility,banner), update (visibility,banner) on public.mg_profiles to authenticated;
grant update (visibility) on public.mg_posts to authenticated;
create policy "Authors change their own post audience" on public.mg_posts for update to authenticated
  using ((select auth.uid())=owner) with check ((select auth.uid())=owner);

-- Only return authorization for the current viewer. The underlying two
-- follow records remain private and cannot be read through these functions.
create function muster_private.mg_can_view_member(member_id uuid)
returns boolean language sql stable security definer set search_path='' as $$
  select member_id is null or member_id=(select auth.uid())
    or not exists(select 1 from public.mg_profiles p where p.owner=member_id and p.visibility='mutual')
    or (
      exists(select 1 from public.mg_member_follows f where f.owner=(select auth.uid()) and f.followed=member_id)
      and exists(select 1 from public.mg_member_follows f where f.owner=member_id and f.followed=(select auth.uid()))
    );
$$;
revoke all on function muster_private.mg_can_view_member(uuid) from public;
grant execute on function muster_private.mg_can_view_member(uuid) to anon,authenticated;

create function muster_private.mg_can_view_post(author_id uuid,audience text)
returns boolean language sql stable security definer set search_path='' as $$
  select muster_private.mg_can_view_member(author_id) and (
    author_id=(select auth.uid()) or audience='public'
    or (
      exists(select 1 from public.mg_member_follows f where f.owner=(select auth.uid()) and f.followed=author_id)
      and (audience='followers' or
        (audience='mutual' and exists(select 1 from public.mg_member_follows f where f.owner=author_id and f.followed=(select auth.uid()))))
    )
  );
$$;
revoke all on function muster_private.mg_can_view_post(uuid,text) from public;
grant execute on function muster_private.mg_can_view_post(uuid,text) to anon,authenticated;

create policy "Enforce profile audience" on public.mg_profiles as restrictive for select
  using (muster_private.mg_can_view_member(owner));
create policy "Enforce post audience" on public.mg_posts as restrictive for select
  using (muster_private.mg_can_view_post(owner,visibility));
create policy "Enforce audience on post comments" on public.mg_comments as restrictive for select
  using (exists(select 1 from public.mg_posts p where p.id=post_id));
create policy "Only the post audience can comment" on public.mg_comments as restrictive for insert to authenticated
  with check (exists(select 1 from public.mg_posts p where p.id=post_id));
create policy "Respect profile audience for unit tags" on public.mg_unit_tags as restrictive for select
  using (muster_private.mg_can_view_member(owner));
create policy "Respect profile audience for achievements" on public.mg_profile_achievements as restrictive for select
  using (muster_private.mg_can_view_member(owner));

create or replace function public.mg_founding_badges(member_ids uuid[])
returns table(member uuid)
language sql stable security invoker set search_path='' as $$
  select badges.member from muster_private.mg_founding_badges(member_ids) badges
  where muster_private.mg_can_view_member(badges.member);
$$;
