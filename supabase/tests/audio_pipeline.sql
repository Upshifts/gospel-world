-- GOSPEL WORLD · M3 · Audio pipeline tests
--
-- Runs inside one transaction and always rolls back: no test data remains.
-- It ends by raising an exception that reports the result.

do $$
declare
  c_owner constant uuid := 'bbbbbbbb-0000-4000-8000-0000000000a1';
  c_other constant uuid := 'bbbbbbbb-0000-4000-8000-0000000000a2';
  c_artist constant uuid := 'cccccccc-0000-4000-8000-0000000000a1';
  c_song constant uuid := 'dddddddd-0000-4000-8000-0000000000a1';
  c_orig_sha constant text := repeat('a', 64);
  v_good text;
  v_variants jsonb := '[
    {"variant":"aac_256","key":"songs/x/aac_256.m4a","bitrate_kbps":256,"sha256":"1111111111111111111111111111111111111111111111111111111111111111","bytes":1},
    {"variant":"aac_96","key":"songs/x/aac_96.m4a","bitrate_kbps":96,"sha256":"2222222222222222222222222222222222222222222222222222222222222222","bytes":1}
  ]';
  cnt int; val text; bitrate int; n int; primary_key text; is_public boolean;
  passes int := 0;
  fails text := '';
begin
  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);

  insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, created_at, updated_at) values
    (c_owner, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'pipe-owner@test.invalid', '{"display_name":"Owner"}', now(), now()),
    (c_other, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'pipe-other@test.invalid', '{"display_name":"Other"}', now(), now());
  insert into public.artists (id, owner_profile_id, slug, stage_name, status, verified_at)
    values (c_artist, c_owner, 'pipe-artist', 'Pipe Artist', 'verified', now());
  insert into public.songs (id, primary_artist_id, track_no, title, status)
    values (c_song, c_artist, 1, 'Pipe Song', 'draft');
  insert into public.song_media (song_id, audio_quarantine_key)
    values (c_song, 'songs/dddddddd-0000-4000-8000-0000000000a1/on-record.bin');

  -- P01: a result for a key that is not on record is refused
  begin
    perform public.admin_record_transcode(c_song, 'songs/other.bin', c_orig_sha, 'aac', -16, v_variants);
    fails := fails || 'P01 result accepted for a key not on record; ';
  exception when others then passes := passes + 1;
  end;

  -- P02: an empty variants list is refused
  begin
    perform public.admin_record_transcode(c_song, 'songs/dddddddd-0000-4000-8000-0000000000a1/on-record.bin', c_orig_sha, 'aac', -16, '[]');
    fails := fails || 'P02 empty variants accepted; ';
  exception when others then passes := passes + 1;
  end;

  -- P03: variants that are not an array are refused
  begin
    perform public.admin_record_transcode(c_song, 'songs/dddddddd-0000-4000-8000-0000000000a1/on-record.bin', c_orig_sha, 'aac', -16, '{"a":1}');
    fails := fails || 'P03 non-array variants accepted; ';
  exception when others then passes := passes + 1;
  end;

  -- P04: a matching result is stored, with the highest bitrate as the primary variant
  perform public.admin_record_transcode(c_song, 'songs/dddddddd-0000-4000-8000-0000000000a1/on-record.bin', c_orig_sha, 'aac', -16, v_variants);
  select bitrate_kbps, audio_published_key, jsonb_array_length(variants)
    into bitrate, primary_key, n from public.song_media where song_id = c_song;
  if bitrate = 256 and primary_key = 'songs/x/aac_256.m4a' and n = 2 then passes := passes + 1;
  else fails := fails || 'P04 stored values wrong (bitrate ' || coalesce(bitrate::text, 'null') || '); '; end if;

  -- P05: the stored original hash is the one supplied
  select sha256 into val from public.song_media where song_id = c_song;
  if val = c_orig_sha then passes := passes + 1;
  else fails := fails || 'P05 original hash not stored; '; end if;

  -- P06: the result is audited
  select count(*) into cnt from public.admin_audit_log where action = 'audio.transcoded' and entity_id = c_song;
  if cnt >= 1 then passes := passes + 1;
  else fails := fails || 'P06 transcode not audited; '; end if;

  -- P07: anonymous clients cannot call the recording function
  perform set_config('request.jwt.claims', '{"role":"anon"}', true);
  set local role anon;
  begin
    perform public.admin_record_transcode(c_song, 'songs/dddddddd-0000-4000-8000-0000000000a1/on-record.bin', c_orig_sha, 'aac', -16, v_variants);
    fails := fails || 'P07 anon executed admin_record_transcode; ';
  exception when others then passes := passes + 1;
  end;
  reset role;

  -- P08: the quarantine and published buckets are private
  select public into is_public from storage.buckets where id = 'quarantine';
  if is_public = false then passes := passes + 1;
  else fails := fails || 'P08 quarantine bucket is public; '; end if;
  select public into is_public from storage.buckets where id = 'published';
  if is_public = false then passes := passes + 1;
  else fails := fails || 'P08b published bucket is public; '; end if;

  -- P09: an artist cannot see quarantine objects, even their own song's
  perform set_config('request.jwt.claims', json_build_object('sub', c_owner, 'role', 'authenticated')::text, true);
  set local role authenticated;
  begin
    select count(*) into cnt from storage.objects where bucket_id = 'quarantine';
    if cnt = 0 then passes := passes + 1;
    else fails := fails || 'P09 artist can list quarantine objects; '; end if;
  exception when others then passes := passes + 1;
  end;
  reset role;

  -- P10: a different artist cannot call the recording function either
  perform set_config('request.jwt.claims', json_build_object('sub', c_other, 'role', 'authenticated')::text, true);
  set local role authenticated;
  begin
    perform public.admin_record_transcode(c_song, 'songs/dddddddd-0000-4000-8000-0000000000a1/on-record.bin', c_orig_sha, 'aac', -16, v_variants);
    fails := fails || 'P10 authenticated user executed admin_record_transcode; ';
  exception when others then passes := passes + 1;
  end;
  reset role;

  if fails = '' then
    raise exception 'RESULT: % checks passed, 0 failed (transaction rolled back)', passes;
  else
    raise exception 'RESULT: % passed; FAILURES: %', passes, fails;
  end if;
end
$$;
