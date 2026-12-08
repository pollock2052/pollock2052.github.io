create table public.mg_profile_achievements (
  owner uuid not null references auth.users(id) on delete cascade,
  achievement text not null check (achievement in ('first_post','completed_biography','posted_photo','first_follower')),
  primary key (owner,achievement)
);
alter table public.mg_profile_achievements enable row level security;
revoke all on public.mg_profile_achievements from public,anon,authenticated;
grant select on public.mg_profile_achievements to anon,authenticated;
create policy "Read earned achievements on visible profiles" on public.mg_profile_achievements for select
  using (
    owner=(select auth.uid())
    or exists(select 1 from public.mg_profiles p where p.owner=mg_profile_achievements.owner)
    or exists(select 1 from public.mg_posts p where p.owner=mg_profile_achievements.owner)
    or exists(select 1 from public.mg_unit_tags t where t.owner=mg_profile_achievements.owner)
  );

create function muster_private.mg_award_profile_achievements()
returns trigger language plpgsql security definer set search_path='' as $$
begin
  if tg_table_name='mg_posts' then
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
revoke all on function muster_private.mg_award_profile_achievements() from public,anon,authenticated;
create trigger mg_post_profile_achievements after insert or update of photo on public.mg_posts
  for each row execute function muster_private.mg_award_profile_achievements();
create trigger mg_bio_profile_achievement after insert or update of bio on public.mg_profiles
  for each row execute function muster_private.mg_award_profile_achievements();
create trigger mg_first_follower_achievement after insert on public.mg_member_follows
  for each row execute function muster_private.mg_award_profile_achievements();

insert into public.mg_profile_achievements(owner,achievement)
select owner,'first_post' from public.mg_posts
union select owner,'posted_photo' from public.mg_posts where photo is not null
union select owner,'completed_biography' from public.mg_profiles where nullif(btrim(bio),'') is not null
union select followed,'first_follower' from public.mg_member_follows
on conflict do nothing;
