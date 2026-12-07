alter table public.mg_comments
  add column parent_id uuid,
  add column deleted_at timestamptz,
  add constraint mg_comments_id_post_unique unique (id, post_id),
  add constraint mg_comments_parent_same_post foreign key (parent_id, post_id)
    references public.mg_comments(id, post_id) on delete cascade,
  add constraint mg_comments_not_own_parent check (parent_id is distinct from id);

create index mg_comments_thread_lookup
  on public.mg_comments (post_id, parent_id, created_at);

revoke insert on public.mg_comments from authenticated;
grant insert (owner, post_id, parent_id, name, body) on public.mg_comments to authenticated;
grant update (deleted_at) on public.mg_comments to authenticated;

create policy "Authors remove own comments"
  on public.mg_comments for update to authenticated
  using ((select auth.uid()) = owner and deleted_at is null)
  with check ((select auth.uid()) = owner and deleted_at is not null);

create function public.mg_redact_deleted_comment()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.deleted_at is not null and old.deleted_at is null then
    new.deleted_at := statement_timestamp();
    new.body := 'Comment deleted';
    new.name := 'Deleted member';
  end if;
  return new;
end;
$$;

revoke execute on function public.mg_redact_deleted_comment() from public, anon, authenticated;
create trigger mg_redact_deleted_comment
  before update of deleted_at on public.mg_comments
  for each row execute function public.mg_redact_deleted_comment();
