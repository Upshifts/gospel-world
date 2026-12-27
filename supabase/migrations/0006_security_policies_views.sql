-- GOSPEL WORLD · M1 · Row-level security, column grants and public views
--
-- Principles:
--   * RLS is enabled on every table in public. A table with no matching policy denies access.
--   * Clients never change status, rights decisions, roles or storage keys.
--     Those changes go through Edge Functions that use the service role.
--   * Anonymous users read the catalogue only through the public_* views.
--   * Views select explicit columns only, and never expose song_media.

-- ---------------------------------------------------------------------------
-- Ownership helpers
-- ---------------------------------------------------------------------------
create or replace function public.owns_artist(_artist_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.artists a
    where a.id = _artist_id and a.owner_profile_id = auth.uid()
  );
$$;

create or replace function public.owns_song(_song_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.songs s
    join public.artists a on a.id = s.primary_artist_id
    where s.id = _song_id and a.owner_profile_id = auth.uid()
  );
$$;

create or replace function public.owns_album(_album_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.albums al
    join public.artists a on a.id = al.primary_artist_id
    where al.id = _album_id and a.owner_profile_id = auth.uid()
  );
$$;

create or replace function public.owns_playlist(_playlist_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.playlists p
    where p.id = _playlist_id and p.owner_id = auth.uid()
  );
$$;

create or replace function public.is_staff()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.has_role(auth.uid(), 'admin') or public.has_role(auth.uid(), 'moderator');
$$;

-- ---------------------------------------------------------------------------
-- Enable RLS everywhere, and start from no privileges for client roles.
-- ---------------------------------------------------------------------------
do $$
declare
  t record;
begin
  for t in select tablename from pg_tables where schemaname = 'public' loop
    execute format('alter table public.%I enable row level security', t.tablename);
    execute format('revoke all on public.%I from anon, authenticated', t.tablename);
  end loop;
end
$$;

-- ---------------------------------------------------------------------------
-- Reference data: readable by everyone. Written by the service role only.
-- ---------------------------------------------------------------------------
grant select on public.countries, public.languages, public.genres to anon, authenticated;

create policy countries_read on public.countries for select to anon, authenticated using (true);
create policy languages_read on public.languages for select to anon, authenticated using (true);
create policy genres_read on public.genres for select to anon, authenticated using (true);

-- ---------------------------------------------------------------------------
-- Profiles and roles
-- ---------------------------------------------------------------------------
grant select on public.profiles to authenticated;
grant update (username, display_name, avatar_key, country_code, preferred_language)
  on public.profiles to authenticated;

create policy profiles_read_own on public.profiles
  for select to authenticated using (id = auth.uid());
create policy profiles_update_own on public.profiles
  for update to authenticated using (id = auth.uid() and deleted_at is null)
  with check (id = auth.uid());

grant select on public.user_roles to authenticated;
create policy user_roles_read_own on public.user_roles
  for select to authenticated using (user_id = auth.uid());

-- Public, non-sensitive profile fields for other users.
create view public.public_profiles
with (security_invoker = false) as
select p.id, p.username, p.display_name, p.avatar_key, p.country_code
from public.profiles p
where p.deleted_at is null and p.username is not null;

grant select on public.public_profiles to anon, authenticated;

-- ---------------------------------------------------------------------------
-- Artists
-- ---------------------------------------------------------------------------
grant select on public.artists to authenticated;
grant insert (owner_profile_id, slug, stage_name, country_code) on public.artists to authenticated;
grant update (stage_name, country_code, slug) on public.artists to authenticated;

create policy artists_read on public.artists for select to authenticated
  using (status = 'verified' or owner_profile_id = auth.uid() or public.is_staff());
create policy artists_insert_own on public.artists for insert to authenticated
  with check (owner_profile_id = auth.uid() and status = 'draft');
create policy artists_update_own on public.artists for update to authenticated
  using (owner_profile_id = auth.uid() and status in ('draft', 'pending', 'verified'))
  with check (owner_profile_id = auth.uid());

grant select, insert, update (bio, website, social_links, header_key) on public.artist_profiles to authenticated;
grant select on public.artist_languages to authenticated;
grant insert, delete on public.artist_languages to authenticated;

create policy artist_profiles_read on public.artist_profiles for select to authenticated
  using (public.owns_artist(artist_id) or public.is_staff()
         or exists (select 1 from public.artists a where a.id = artist_id and a.status = 'verified'));
create policy artist_profiles_insert_own on public.artist_profiles for insert to authenticated
  with check (public.owns_artist(artist_id));
create policy artist_profiles_update_own on public.artist_profiles for update to authenticated
  using (public.owns_artist(artist_id)) with check (public.owns_artist(artist_id));

create policy artist_languages_read on public.artist_languages for select to authenticated
  using (public.owns_artist(artist_id) or public.is_staff());
create policy artist_languages_write_own on public.artist_languages for all to authenticated
  using (public.owns_artist(artist_id)) with check (public.owns_artist(artist_id));

-- Public artist view: verified artists only.
create view public.public_artists
with (security_invoker = false) as
select a.id, a.slug, a.stage_name, a.country_code, a.verified_at,
       ap.bio, ap.website, ap.social_links, ap.header_key
from public.artists a
left join public.artist_profiles ap on ap.artist_id = a.id
where a.status = 'verified';

grant select on public.public_artists to anon, authenticated;

-- ---------------------------------------------------------------------------
-- Labels
-- ---------------------------------------------------------------------------
grant select on public.labels to authenticated;
create policy labels_read on public.labels for select to authenticated
  using (owner_profile_id = auth.uid() or public.is_staff());

-- ---------------------------------------------------------------------------
-- Albums and songs: artists manage drafts they own. Status is never client-writable.
-- ---------------------------------------------------------------------------
grant select on public.albums, public.songs to authenticated;
grant insert (primary_artist_id, label_id, slug, title, release_type, release_date, release_country)
  on public.albums to authenticated;
grant update (label_id, slug, title, release_type, release_date, release_country)
  on public.albums to authenticated;

create policy albums_read on public.albums for select to authenticated
  using (status = 'published' or public.owns_album(id) or public.is_staff());
create policy albums_insert_own on public.albums for insert to authenticated
  with check (public.owns_artist(primary_artist_id) and status = 'draft');
create policy albums_update_draft on public.albums for update to authenticated
  using (public.owns_album(id) and status in ('draft', 'changes_requested'))
  with check (public.owns_album(id) and status in ('draft', 'changes_requested'));

grant insert (album_id, primary_artist_id, track_no, disc_no, title, duration_ms, isrc, language_iso_639_3)
  on public.songs to authenticated;
grant update (album_id, track_no, disc_no, title, duration_ms, isrc, language_iso_639_3)
  on public.songs to authenticated;

create policy songs_read on public.songs for select to authenticated
  using (status = 'published' or public.owns_song(id) or public.is_staff());
create policy songs_insert_own on public.songs for insert to authenticated
  with check (public.owns_artist(primary_artist_id) and status = 'draft');
create policy songs_update_draft on public.songs for update to authenticated
  using (public.owns_song(id) and status in ('draft', 'changes_requested'))
  with check (public.owns_artist(primary_artist_id) and status in ('draft', 'changes_requested'));

-- Storage keys and file facts: service role only. No client policy exists.
-- Credits and genres: owners manage them on their own drafts.
grant select, insert, delete on public.song_artists to authenticated;
grant select, insert, delete on public.song_genres to authenticated;

create policy song_artists_read on public.song_artists for select to authenticated
  using (public.owns_song(song_id) or public.is_staff()
         or exists (select 1 from public.songs s where s.id = song_id and s.status = 'published'));
create policy song_artists_write_draft on public.song_artists for all to authenticated
  using (public.owns_song(song_id)) with check (public.owns_song(song_id));

create policy song_genres_read on public.song_genres for select to authenticated
  using (public.owns_song(song_id) or public.is_staff()
         or exists (select 1 from public.songs s where s.id = song_id and s.status = 'published'));
create policy song_genres_write_draft on public.song_genres for all to authenticated
  using (public.owns_song(song_id)) with check (public.owns_song(song_id));

-- Artwork rows: owners and staff read; writes happen through the service role.
grant select on public.album_artwork to authenticated;
create policy album_artwork_read on public.album_artwork for select to authenticated
  using (public.owns_album(album_id) or public.is_staff());

-- Lyrics: owners and staff read; published lyrics are exposed via public_lyrics.
grant select on public.lyrics to authenticated;
create policy lyrics_read on public.lyrics for select to authenticated
  using (public.is_staff()
         or exists (select 1 from public.songs s where s.id = song_id and public.owns_song(s.id)));

-- ---------------------------------------------------------------------------
-- Rights: artists see their own licence metadata but never the document key.
-- Creation is allowed (pending only, enforced by trigger). Decisions are not.
-- ---------------------------------------------------------------------------
grant select (id, song_id, album_id, rights_holder_name, rights_holder_type, permission_source,
              cc_licence_code, scope, streaming_allowed, offline_allowed, commercial_use_allowed,
              lyrics_allowed, worldwide, territories, excluded_territories, valid_from,
              valid_until, status, verified_at, notes, created_at)
  on public.music_licences to authenticated;
grant insert (song_id, album_id, rights_holder_name, rights_holder_type, permission_source,
              cc_licence_code, scope, streaming_allowed, offline_allowed, commercial_use_allowed,
              lyrics_allowed, worldwide, territories, excluded_territories, valid_from,
              valid_until, created_by, notes)
  on public.music_licences to authenticated;

create policy music_licences_read_owner on public.music_licences for select to authenticated
  using ((song_id is not null and public.owns_song(song_id))
         or (album_id is not null and public.owns_album(album_id))
         or public.is_staff());
create policy music_licences_insert_owner on public.music_licences for insert to authenticated
  with check (created_by = auth.uid()
              and ((song_id is not null and public.owns_song(song_id))
                   or (album_id is not null and public.owns_album(album_id))));

-- ---------------------------------------------------------------------------
-- Submissions: artists create and read their own. Status moves through functions.
-- ---------------------------------------------------------------------------
grant select on public.submissions, public.submission_events to authenticated;
grant insert (artist_id, submitted_by, kind, album_id, song_id) on public.submissions to authenticated;

create policy submissions_read on public.submissions for select to authenticated
  using (submitted_by = auth.uid() or public.owns_artist(artist_id) or public.is_staff());
create policy submissions_insert_own on public.submissions for insert to authenticated
  with check (submitted_by = auth.uid() and public.owns_artist(artist_id) and status = 'draft');

create policy submission_events_read on public.submission_events for select to authenticated
  using (exists (select 1 from public.submissions s where s.id = submission_id
                 and (s.submitted_by = auth.uid() or public.owns_artist(s.artist_id) or public.is_staff())));

-- ---------------------------------------------------------------------------
-- Copyright and audit: staff read only. Writes via the service role.
-- ---------------------------------------------------------------------------
grant select on public.copyright_reports, public.takedown_actions, public.admin_audit_log to authenticated;
create policy copyright_reports_staff_read on public.copyright_reports for select to authenticated
  using (public.is_staff());
create policy takedown_actions_staff_read on public.takedown_actions for select to authenticated
  using (public.is_staff());
create policy admin_audit_log_admin_read on public.admin_audit_log for select to authenticated
  using (public.has_role(auth.uid(), 'admin'));

-- ---------------------------------------------------------------------------
-- Library: users own their playlists, favourites, follows, history and downloads.
-- ---------------------------------------------------------------------------
grant select, insert, update (title, description, cover_key, visibility), delete on public.playlists to authenticated;
create policy playlists_read on public.playlists for select to anon, authenticated
  using (visibility in ('public', 'unlisted') or owner_id = auth.uid() or public.is_staff());
create policy playlists_insert_own on public.playlists for insert to authenticated
  with check (owner_id = auth.uid());
create policy playlists_update_own on public.playlists for update to authenticated
  using (owner_id = auth.uid()) with check (owner_id = auth.uid());
create policy playlists_delete_own on public.playlists for delete to authenticated
  using (owner_id = auth.uid());
grant select on public.playlists to anon;

grant select on public.playlist_items to anon, authenticated;
grant insert, delete on public.playlist_items to authenticated;
grant update (position) on public.playlist_items to authenticated;
create policy playlist_items_read on public.playlist_items for select to anon, authenticated
  using (exists (select 1 from public.playlists p where p.id = playlist_id
                 and (p.visibility in ('public', 'unlisted') or p.owner_id = auth.uid())));
create policy playlist_items_write_own on public.playlist_items for all to authenticated
  using (public.owns_playlist(playlist_id)) with check (public.owns_playlist(playlist_id));

grant select, insert, delete on public.favourite_songs to authenticated;
create policy favourite_songs_own on public.favourite_songs for select to authenticated
  using (user_id = auth.uid());
create policy favourite_songs_insert_own on public.favourite_songs for insert to authenticated
  with check (user_id = auth.uid());
create policy favourite_songs_delete_own on public.favourite_songs for delete to authenticated
  using (user_id = auth.uid());

grant select, insert, delete on public.follows to authenticated;
create policy follows_own on public.follows for select to authenticated using (user_id = auth.uid());
create policy follows_insert_own on public.follows for insert to authenticated with check (user_id = auth.uid());
create policy follows_delete_own on public.follows for delete to authenticated using (user_id = auth.uid());

-- Listening history: the user can read and delete their own. Writes come from the
-- stats-ingest function with the service role, so clients cannot forge history.
grant select, delete on public.listening_history to authenticated;
create policy listening_history_own_read on public.listening_history for select to authenticated
  using (user_id = auth.uid());
create policy listening_history_own_delete on public.listening_history for delete to authenticated
  using (user_id = auth.uid());

grant select, delete on public.downloads to authenticated;
create policy downloads_own_read on public.downloads for select to authenticated using (user_id = auth.uid());
create policy downloads_own_delete on public.downloads for delete to authenticated using (user_id = auth.uid());

-- Analytics: artists read daily aggregates for their own songs only.
-- Raw stream_events have no client policy at all.
grant select on public.song_daily_stats to authenticated;
create policy song_daily_stats_owner_read on public.song_daily_stats for select to authenticated
  using (public.owns_song(song_id) or public.is_staff());

-- Featured slots: public while live. Written by staff via the service role.
grant select on public.featured_slots to anon, authenticated;
create policy featured_slots_live on public.featured_slots for select to anon, authenticated
  using (now() between starts_at and ends_at);

-- ---------------------------------------------------------------------------
-- Public catalogue views (the only anonymous read path)
-- ---------------------------------------------------------------------------
create view public.public_songs
with (security_invoker = false) as
select
  s.id,
  s.title,
  s.track_no,
  s.disc_no,
  s.duration_ms,
  s.isrc,
  s.language_iso_639_3,
  s.published_at,
  s.album_id,
  s.primary_artist_id,
  al.slug        as album_slug,
  al.title       as album_title,
  a.slug         as artist_slug,
  a.stage_name   as artist_stage_name,
  lic.rights_holder_name,
  lic.permission_source,
  lic.cc_licence_code,
  lic.commercial_use_allowed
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

grant select on public.public_songs to anon, authenticated;

create view public.public_albums
with (security_invoker = false) as
select
  al.id,
  al.slug,
  al.title,
  al.release_type,
  al.release_date,
  al.release_country,
  al.primary_artist_id,
  a.slug       as artist_slug,
  a.stage_name as artist_stage_name,
  case when public.can_show_artwork(al.id) then cover.key end as cover_key
from public.albums al
join public.artists a on a.id = al.primary_artist_id
left join public.album_artwork cover on cover.album_id = al.id and cover.kind = 'cover'
where al.status = 'published';

grant select on public.public_albums to anon, authenticated;

create view public.public_lyrics
with (security_invoker = false) as
select ly.song_id, ly.language_iso_639_3, ly.body
from public.lyrics ly
join public.songs s on s.id = ly.song_id
join public.music_licences l on l.id = ly.licence_id
where ly.status = 'verified'
  and s.status = 'published'
  and l.status = 'verified'
  and l.lyrics_allowed;

grant select on public.public_lyrics to anon, authenticated;

-- ---------------------------------------------------------------------------
-- Functions: only the service role may call rights and entitlement logic.
-- ---------------------------------------------------------------------------
revoke execute on all functions in schema public from public, anon, authenticated;

grant execute on function public.has_role(uuid, text) to authenticated;
grant execute on function public.owns_artist(uuid) to authenticated;
grant execute on function public.owns_song(uuid) to authenticated;
grant execute on function public.owns_album(uuid) to authenticated;
grant execute on function public.owns_playlist(uuid) to authenticated;
grant execute on function public.is_staff() to authenticated;
grant execute on function public.is_rights_admin() to authenticated;
grant execute on function public.can_show_artwork(uuid, timestamptz) to anon, authenticated;

grant execute on all functions in schema public to service_role;
