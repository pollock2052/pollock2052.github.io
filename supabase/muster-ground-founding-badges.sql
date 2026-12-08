-- Project only a badge flag onto account IDs already visible on Muster Ground.
-- Account names, emails, identity claims, and signup dates stay private.
create function muster_private.mg_founding_badges(member_ids uuid[])
returns table(member uuid)
language sql stable security definer set search_path='' as $$
  with founders as (
    select u.id
    from auth.users u
    where exists (select 1 from auth.identities i where i.user_id=u.id and i.provider='google')
    order by u.created_at nulls last,u.id
    limit 10
  )
  select f.id from founders f
  where f.id=any(member_ids) and (
    f.id=(select auth.uid())
    or exists(select 1 from public.mg_profiles p where p.owner=f.id)
    or exists(select 1 from public.mg_posts p where p.owner=f.id and muster_private.mg_visible('post',p.id))
    or exists(select 1 from public.mg_comments c where c.owner=f.id and c.deleted_at is null
      and muster_private.mg_visible('comment',c.id) and muster_private.mg_visible('post',c.post_id))
    or exists(select 1 from public.mg_event_comments c where c.owner=f.id and c.deleted_at is null
      and muster_private.mg_visible('event_comment',c.id) and muster_private.mg_visible('event',c.event_id))
  );
$$;
revoke all on function muster_private.mg_founding_badges(uuid[]) from public;
grant execute on function muster_private.mg_founding_badges(uuid[]) to anon,authenticated;

create function public.mg_founding_badges(member_ids uuid[])
returns table(member uuid)
language sql stable security invoker set search_path='' as $$
  select member from muster_private.mg_founding_badges(member_ids);
$$;
revoke all on function public.mg_founding_badges(uuid[]) from public;
grant execute on function public.mg_founding_badges(uuid[]) to anon,authenticated;
