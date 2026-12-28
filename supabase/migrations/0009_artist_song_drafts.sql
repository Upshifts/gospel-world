-- GOSPEL WORLD · M4 · Artists create and edit their own draft songs
--
-- Artists may create songs for their own artist, and edit them while they are
-- drafts or have changes requested. Status, rights decisions and publishing stay
-- with the system, so an artist can never publish a song directly.


grant insert (primary_artist_id, album_id, track_no, disc_no, title, duration_ms, isrc, language_iso_639_3)
  on public.songs to authenticated;
grant update (album_id, track_no, disc_no, title, duration_ms, isrc, language_iso_639_3)
  on public.songs to authenticated;

create policy songs_owner_insert on public.songs
  for insert to authenticated
  with check (status = 'draft' and private.owns_artist(primary_artist_id));

create policy songs_owner_update on public.songs
  for update to authenticated
  using (status in ('draft', 'changes_requested') and private.owns_artist(primary_artist_id))
  with check (status in ('draft', 'changes_requested') and private.owns_artist(primary_artist_id));
