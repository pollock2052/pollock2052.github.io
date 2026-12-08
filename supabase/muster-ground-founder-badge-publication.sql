-- An Owner must explicitly opt their follows into the public badge.
-- The only public signal is the achievement on the recipient's profile.
create table muster_private.mg_founder_badge_publishers (
  member uuid primary key references auth.users(id) on delete cascade
);
revoke all on muster_private.mg_founder_badge_publishers from public,anon,authenticated;

alter table public.mg_profile_achievements
  add column founder_badge_public boolean not null default false;

alter policy "Founder follow badge is personal" on public.mg_profile_achievements
  using (achievement <> 'followed_by_founder' or founder_badge_public or owner=(select auth.uid()));

create or replace function muster_private.mg_sync_founder_follow_achievement()
returns trigger language plpgsql security definer set search_path='' as $$
begin
  if tg_op='INSERT' then
    if exists(select 1 from muster_private.mg_staff where member=new.owner and role='owner') then
      insert into public.mg_profile_achievements(owner,achievement,founder_badge_public)
        values(new.followed,'followed_by_founder',exists(
          select 1 from muster_private.mg_founder_badge_publishers where member=new.owner
        ))
        on conflict (owner,achievement) do update
        set founder_badge_public=excluded.founder_badge_public;
    end if;
    return new;
  end if;
  if exists(select 1 from muster_private.mg_staff where member=old.owner and role='owner') then
    delete from public.mg_profile_achievements where owner=old.followed and achievement='followed_by_founder';
  end if;
  return old;
end;
$$;
