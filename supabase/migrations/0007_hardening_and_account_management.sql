-- GOSPEL WORLD · M2 · Security hardening, account management and role administration
--
-- 1. Move row-policy helpers to a private schema the API does not expose.
-- 2. Rebuild public views to run as the caller (security_invoker), with
--    column-limited anonymous access and row policies doing the filtering.
-- 3. Remove anonymous execution of can_show_artwork (no longer needed).
-- 4. Let attribution columns outlive a deleted account (audit integrity).
-- 5. Account deletion pre-check and role administration, service role only.

-- ---------------------------------------------------------------------------
-- 1. Private helper schema
-- ---------------------------------------------------------------------------
create schema if not exists private;
grant usage on schema private to authenticated, service_role;

alter function public.has_role(uuid, text) set schema private;
alter function public.owns_artist(uuid) set schema private;
alter function public.owns_song(uuid) set schema private;
alter function public.owns_album(uuid) set schema private;
alter function public.owns_playlist(uuid) set schema private;
alter function public.is_staff() set schema private;
alter function public.is_rights_admin() set schema private;

-- Bodies that called the moved helpers by their old names
create or replace function private.is_rights_admin()
returns boolean language sql stable security definer set search_path = ''
as $$
  select coalesce(auth.role(), '') = 'service_role'
      or private.has_role(auth.uid(), 'admin');
$$;

create or replace function private.is_staff()
returns boolean language sql stable security definer set search_path = ''
as $$
  select private.has_role(auth.uid(), 'admin') or private.has_role(auth.uid(), 'moderator');
$$;

create or replace function public.protect_profile_reserved_columns()
returns trigger language plpgsql set search_path = ''
as $$
begin
  if new.deleted_at is distinct from old.deleted_at and not private.is_rights_admin() then
    raise exception 'deleted_at is reserved for the account deletion process';
  end if;
  return new;
end;
$$;

create or replace function public.guard_licence_decisions()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if private.is_rights_admin() then
    return new;
  end if;

  if tg_op = 'INSERT' then
    if new.status <> 'pending' or new.verified_by is not null or new.verified_at is not null then
      raise exception 'only rights admins can set a licence decision';
    end if;
    return new;
  end if;

  if new.status is distinct from old.status
     or new.verified_by is distinct from old.verified_by
     or new.verified_at is distinct from old.verified_at
     or new.streaming_allowed is distinct from old.streaming_allowed
     or new.offline_allowed is distinct from old.offline_allowed
     or new.lyrics_allowed is distinct from old.lyrics_allowed
     or new.territories is distinct from old.territories
     or new.excluded_territories is distinct from old.excluded_territories
     or new.worldwide is distinct from old.worldwide
     or new.valid_from is distinct from old.valid_from
     or new.valid_until is distinct from old.valid_until then
    raise exception 'only rights admins can change a licence decision';
  end if;
  return new;
end;
$$;

-- Staff can read all profiles and roles (user management)
create policy profiles_staff_read on public.profiles
  for select to authenticated using (private.is_staff());
create policy user_roles_staff_read on public.user_roles
  for select to authenticated using (private.is_staff());

-- ---------------------------------------------------------------------------
-- 2. Public views rebuilt as invoker views, with anonymous column grants
-- ---------------------------------------------------------------------------
drop view if exists public.public_profiles;
drop view if exists public.public_artists;
drop view if exists public.public_songs;
drop view if exists public.public_albums;
drop view if exists public.public_lyrics;

-- Profiles: public fields only, for users who are not deleted
grant select (id, username, display_name, avatar_key, country_code) on public.profiles to anon;
create policy profiles_public_read on public.profiles
  for select to anon, authenticated
  using (deleted_at is null and username is not null);

-- Artists: never expose owner_profile_id to anonymous users
grant select (id, slug, stage_name, country_code, status, verified_at) on public.artists to anon;
create policy artists_public_read on public.artists
  for select to anon using (status = 'verified');

grant select (artist_id, bio, website, social_links, header_key) on public.artist_profiles to anon;
create policy artist_profiles_public_read on public.artist_profiles
  for select to anon
  using (exists (select 1 from public.artists a where a.id = artist_id and a.status = 'verified'));

-- Albums and songs: published rows only. Status and storage keys are not exposed
-- through these columns (song_media is never granted to anon).
grant select (id, primary_artist_id, label_id, slug, title, release_type, release_date, release_country, status)
  on public.albums to anon;
create policy albums_public_read on public.albums
  for select to anon using (status = 'published');

grant select (id, album_id, primary_artist_id, track_no, disc_no, title, duration_ms, isrc,
              language_iso_639_3, status, published_at)
  on public.songs to anon;
create policy songs_public_read on public.songs
  for select to anon using (status = 'published');

-- Licences: only verified licences on published songs or published albums.
-- document_key, notes, created_by and verified_by are never granted to anon.
grant select (id, song_id, album_id, rights_holder_name, rights_holder_type, permission_source,
              cc_licence_code, scope, streaming_allowed, offline_allowed, commercial_use_allowed,
              lyrics_allowed, worldwide, territories, excluded_territories, valid_from, valid_until,
              status, verified_at)
  on public.music_licences to anon;
create policy music_licences_public_read on public.music_licences
  for select to anon
  using (
    status = 'verified'
    and (
      (song_id is not null and exists (select 1 from public.songs s
                                        where s.id = song_id and s.status = 'published'))
      or (album_id is not null and scope = 'artwork' and exists (select 1 from public.albums al
                                        where al.id = album_id and al.status = 'published'))
    )
  );

-- Artwork: visible only while its own licence is verified and in date
grant select (id, album_id, kind, key, width, height, licence_id) on public.album_artwork to anon;
create policy album_artwork_public_read on public.album_artwork
  for select to anon
  using (exists (
    select 1 from public.music_licences l
    where l.id = licence_id
      and l.status = 'verified'
      and l.scope = 'artwork'
      and l.valid_from <= current_date
      and (l.valid_until is null or l.valid_until >= current_date)
      and exists (select 1 from public.albums al where al.id = album_id and al.status = 'published')
  ));

-- Lyrics: verified, on a published song, under a licence that allows lyrics
grant select (song_id, language_iso_639_3, body, status) on public.lyrics to anon;
create policy lyrics_public_read on public.lyrics
  for select to anon
  using (
    status = 'verified'
    and exists (select 1 from public.songs s where s.id = song_id and s.status = 'published')
    and exists (select 1 from public.music_licences l
                where l.id = licence_id and l.status = 'verified' and l.lyrics_allowed)
  );

create view public.public_profiles with (security_invoker = true) as
select id, username, display_name, avatar_key, country_code from public.profiles;

create view public.public_artists with (security_invoker = true) as
select a.id, a.slug, a.stage_name, a.country_code, a.verified_at,
       ap.bio, ap.website, ap.social_links, ap.header_key
from public.artists a
left join public.artist_profiles ap on ap.artist_id = a.id
where a.status = 'verified';

create view public.public_songs with (security_invoker = true) as
select
  s.id, s.title, s.track_no, s.disc_no, s.duration_ms, s.isrc, s.language_iso_639_3,
  s.published_at, s.album_id, s.primary_artist_id,
  al.slug as album_slug, al.title as album_title,
  a.slug as artist_slug, a.stage_name as artist_stage_name,
  lic.rights_holder_name, lic.permission_source, lic.cc_licence_code, lic.commercial_use_allowed
from public.songs s
join public.artists a on a.id = s.primary_artist_id
left join public.albums al on al.id = s.album_id
left join lateral (
  select l.rights_holder_name, l.permission_source, l.cc_licence_code, l.commercial_use_allowed
  from public.music_licences l
  where l.song_id = s.id and l.status = 'verified' and l.streaming_allowed
  order by l.verified_at desc nulls last
  limit 1
) lic on true
where s.status = 'published';

create view public.public_albums with (security_invoker = true) as
select
  al.id, al.slug, al.title, al.release_type, al.release_date, al.release_country,
  al.primary_artist_id, a.slug as artist_slug, a.stage_name as artist_stage_name,
  cover.key as cover_key
from public.albums al
join public.artists a on a.id = al.primary_artist_id
left join public.album_artwork cover on cover.album_id = al.id and cover.kind = 'cover'
where al.status = 'published';

create view public.public_lyrics with (security_invoker = true) as
select ly.song_id, ly.language_iso_639_3, ly.body
from public.lyrics ly
where ly.status = 'verified';

grant select on public.public_profiles, public.public_artists, public.public_songs,
                public.public_albums, public.public_lyrics to anon, authenticated;

-- Playlists: anonymous users see public playlists only. Unlisted playlists need sign-in.
drop policy if exists playlists_read on public.playlists;
create policy playlists_read_authenticated on public.playlists
  for select to authenticated
  using (visibility in ('public', 'unlisted') or owner_id = auth.uid() or private.is_staff());
create policy playlists_read_public on public.playlists
  for select to anon using (visibility = 'public');

drop policy if exists playlist_items_read on public.playlist_items;
create policy playlist_items_read_public on public.playlist_items
  for select to anon
  using (exists (select 1 from public.playlists p where p.id = playlist_id and p.visibility = 'public'));
create policy playlist_items_read_authenticated on public.playlist_items
  for select to authenticated
  using (exists (select 1 from public.playlists p where p.id = playlist_id
                 and (p.visibility in ('public', 'unlisted') or p.owner_id = auth.uid())));

-- ---------------------------------------------------------------------------
-- 3. Anonymous users may not execute the artwork helper
-- ---------------------------------------------------------------------------
revoke execute on function public.can_show_artwork(uuid, timestamptz) from anon, authenticated;

-- Anonymous users never need schema access to the private helpers
revoke usage on schema private from anon;

-- ---------------------------------------------------------------------------
-- 4. Attribution outlives the account.
-- Audit and attribution columns keep the user id as plain data. Owned content
-- (playlists, library, downloads, listening history) still cascades on deletion.
-- ---------------------------------------------------------------------------
alter table public.admin_audit_log drop constraint if exists admin_audit_log_actor_id_fkey;
alter table public.submission_events drop constraint if exists submission_events_actor_id_fkey;
alter table public.takedown_actions drop constraint if exists takedown_actions_actioned_by_fkey;
alter table public.copyright_reports drop constraint if exists copyright_reports_actioned_by_fkey;
alter table public.submissions drop constraint if exists submissions_submitted_by_fkey;
alter table public.submissions drop constraint if exists submissions_reviewer_id_fkey;
alter table public.music_licences drop constraint if exists music_licences_verified_by_fkey;
alter table public.music_licences drop constraint if exists music_licences_created_by_fkey;
alter table public.user_roles drop constraint if exists user_roles_granted_by_fkey;
alter table public.playlist_items drop constraint if exists playlist_items_added_by_fkey;
alter table public.featured_slots drop constraint if exists featured_slots_created_by_fkey;

-- ---------------------------------------------------------------------------
-- 5a. Account deletion pre-check (service role). The Edge Function deletes the
-- auth user afterwards, and the cascades remove the user's owned data.
-- ---------------------------------------------------------------------------
create or replace function public.admin_prepare_account_deletion(p_user uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if exists (select 1 from public.artists where owner_profile_id = p_user) then
    raise exception 'this account owns an artist profile; transfer ownership before deleting the account';
  end if;

  insert into public.admin_audit_log (actor_id, action, entity, entity_id)
    values (p_user, 'account.deletion_started', 'profiles', p_user);
end;
$$;

-- ---------------------------------------------------------------------------
-- 5b. Role administration (service role; the Edge Function verifies the caller)
-- ---------------------------------------------------------------------------
create or replace function public.admin_set_role(
  p_actor uuid,
  p_target uuid,
  p_role text,
  p_grant boolean
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_role not in ('listener', 'artist', 'moderator', 'admin') then
    raise exception 'unknown role %', p_role;
  end if;

  if not private.has_role(p_actor, 'admin') then
    raise exception 'only admins can change roles';
  end if;

  if not p_grant and p_role = 'admin'
     and exists (select 1 from public.user_roles where user_id = p_target and role = 'admin')
     and (select count(*) from public.user_roles where role = 'admin') <= 1 then
    raise exception 'cannot remove the last admin';
  end if;

  if p_grant then
    insert into public.user_roles (user_id, role, granted_by)
      values (p_target, p_role, p_actor)
      on conflict (user_id, role) do nothing;
  else
    delete from public.user_roles where user_id = p_target and role = p_role;
  end if;

  insert into public.admin_audit_log (actor_id, action, entity, entity_id, after)
    values (
      p_actor,
      case when p_grant then 'role.grant' else 'role.revoke' end,
      'user_roles',
      p_target,
      jsonb_build_object('role', p_role)
    );
end;
$$;

-- Only the service role may run these administrative functions
revoke all on function public.admin_prepare_account_deletion(uuid) from public, anon, authenticated;
revoke all on function public.admin_set_role(uuid, uuid, text, boolean) from public, anon, authenticated;
grant execute on function public.admin_prepare_account_deletion(uuid) to service_role;
grant execute on function public.admin_set_role(uuid, uuid, text, boolean) to service_role;
