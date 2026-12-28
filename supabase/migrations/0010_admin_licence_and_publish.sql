-- Rights admins record a licence decision and publish a song. The database still
-- refuses to publish without a verified licence (songs_enforce_publish_rights).

create or replace function public.admin_add_licence(
  p_song_id uuid,
  p_rights_holder_name text,
  p_rights_holder_type text,
  p_permission_source text,
  p_cc_licence_code text,
  p_streaming boolean,
  p_offline boolean,
  p_worldwide boolean,
  p_territories character(2)[],
  p_valid_from date,
  p_valid_until date,
  p_notes text
) returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid;
begin
  if not private.is_rights_admin() then
    raise exception 'rights admins only';
  end if;
  if not exists (select 1 from public.songs where id = p_song_id) then
    raise exception 'song not found';
  end if;

  insert into public.music_licences (
    song_id, rights_holder_name, rights_holder_type, permission_source, cc_licence_code,
    scope, streaming_allowed, offline_allowed, worldwide, territories,
    valid_from, valid_until, status, verified_by, verified_at, notes, created_by
  ) values (
    p_song_id, p_rights_holder_name, p_rights_holder_type, p_permission_source, p_cc_licence_code,
    'audio', coalesce(p_streaming, false), coalesce(p_offline, false), coalesce(p_worldwide, false),
    coalesce(p_territories, '{}'),
    coalesce(p_valid_from, (now() at time zone 'UTC')::date), p_valid_until,
    'verified', auth.uid(), now(), p_notes, auth.uid()
  ) returning id into v_id;

  insert into public.admin_audit_log (actor_id, action, entity, entity_id, after)
  values (auth.uid(), 'licence.verified', 'music_licences', v_id, jsonb_build_object('song_id', p_song_id));

  return v_id;
end;
$$;

create or replace function public.admin_publish_song(p_song_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not private.is_rights_admin() then
    raise exception 'rights admins only';
  end if;

  update public.songs
     set status = 'published'
   where id = p_song_id
     and status in ('draft', 'changes_requested');
  if not found then
    raise exception 'song is not ready to publish';
  end if;

  insert into public.admin_audit_log (actor_id, action, entity, entity_id, after)
  values (auth.uid(), 'song.published', 'songs', p_song_id, '{}'::jsonb);
end;
$$;

revoke all on function public.admin_add_licence(uuid, text, text, text, text, boolean, boolean, boolean, character(2)[], date, date, text) from public, anon;
revoke all on function public.admin_publish_song(uuid) from public, anon;
grant execute on function public.admin_add_licence(uuid, text, text, text, text, boolean, boolean, boolean, character(2)[], date, date, text) to authenticated;
grant execute on function public.admin_publish_song(uuid) to authenticated;
