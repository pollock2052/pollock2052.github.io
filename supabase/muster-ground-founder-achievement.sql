alter table public.mg_profile_achievements
  drop constraint mg_profile_achievements_achievement_check,
  add constraint mg_profile_achievements_achievement_check check (
    achievement in ('first_post','completed_biography','posted_photo','first_follower','followed_by_founder')
  );

-- The new badge is visible only to its recipient. No public view or RPC
-- exposes the founder's follows.
create policy "Founder follow badge is personal" on public.mg_profile_achievements
  as restrictive for select
  using (achievement <> 'followed_by_founder' or owner=(select auth.uid()));

create function muster_private.mg_sync_founder_follow_achievement()
returns trigger language plpgsql security definer set search_path='' as $$
begin
  if tg_op='INSERT' then
    if exists(select 1 from muster_private.mg_staff where member=new.owner and role='owner') then
      insert into public.mg_profile_achievements(owner,achievement)
        values(new.followed,'followed_by_founder') on conflict do nothing;
    end if;
    return new;
  end if;
  if exists(select 1 from muster_private.mg_staff where member=old.owner and role='owner') then
    delete from public.mg_profile_achievements where owner=old.followed and achievement='followed_by_founder';
  end if;
  return old;
end;
$$;
revoke all on function muster_private.mg_sync_founder_follow_achievement() from public,anon,authenticated;

create trigger mg_founder_follow_achievement after insert or delete on public.mg_member_follows
  for each row execute function muster_private.mg_sync_founder_follow_achievement();

insert into public.mg_profile_achievements(owner,achievement)
  select f.followed,'followed_by_founder'
  from public.mg_member_follows f join muster_private.mg_staff s on s.member=f.owner and s.role='owner'
  on conflict do nothing;
