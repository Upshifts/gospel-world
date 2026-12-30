-- GOSPEL WORLD · M1 · Rights, RLS and grant tests
--
-- Runs inside one transaction and always rolls back: no test data remains.
-- It ends by raising an exception that reports the result, so the outcome is
-- visible when run through execute_sql or psql.
--
-- Simulated identities use request.jwt.claims, the same mechanism Supabase uses.

do $$
declare
  c_admin    constant uuid := '44444444-4444-4444-4444-444444444444';
  c_artist1  constant uuid := '11111111-1111-1111-1111-111111111111';
  c_artist2  constant uuid := '22222222-2222-2222-2222-222222222222';
  c_listener constant uuid := '33333333-3333-3333-3333-333333333333';
  a1 uuid; a2 uuid; alb1 uuid; alb2 uuid;
  s1 uuid; s2 uuid; s_draft uuid;
  lic1 uuid; lic2 uuid; lic_art uuid; lic_bad uuid;
  cnt int; val text;
  ag1 uuid; ag2 uuid; hold uuid; rec uuid; comp uuid; sp uuid; k int;
  passes int := 0;
  fails text := '';
begin
  -- =========================================================================
  -- FIXTURES: run as service role (bypasses client rules, triggers still apply)
  -- =========================================================================
  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);

  insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, created_at, updated_at) values
    (c_admin,    '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'admin@test.invalid',   '{"display_name":"Admin"}',    now(), now()),
    (c_artist1,  '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'a1@test.invalid',      '{"display_name":"Artist One"}', now(), now()),
    (c_artist2,  '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'a2@test.invalid',      '{"display_name":"Artist Two"}', now(), now()),
    (c_listener, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'l1@test.invalid',      '{"display_name":"Listener"}',   now(), now());

  insert into public.user_roles (user_id, role) values (c_admin, 'admin');
  insert into public.user_roles (user_id, role) values (c_artist1, 'artist');
  insert into public.user_roles (user_id, role) values (c_artist2, 'artist');

  insert into public.artists (owner_profile_id, slug, stage_name, status, verified_at)
    values (c_artist1, 'artist-one', 'Artist One', 'verified', now()) returning id into a1;
  insert into public.artists (owner_profile_id, slug, stage_name, status, verified_at)
    values (c_artist2, 'artist-two', 'Artist Two', 'verified', now()) returning id into a2;

  insert into public.albums (primary_artist_id, slug, title, status)
    values (a1, 'album-one', 'Album One', 'draft') returning id into alb1;
  insert into public.albums (primary_artist_id, slug, title, status)
    values (a2, 'album-two', 'Album Two', 'draft') returning id into alb2;

  insert into public.songs (album_id, primary_artist_id, track_no, title, status)
    values (alb1, a1, 1, 'Song One', 'draft') returning id into s1;
  insert into public.songs (primary_artist_id, title, status)
    values (a1, 'Song Two', 'draft') returning id into s2;
  insert into public.songs (primary_artist_id, title, status)
    values (a1, 'Draft Only', 'draft') returning id into s_draft;

  -- Pending licences, submitted by the artist
  insert into public.music_licences (song_id, rights_holder_name, rights_holder_type, permission_source,
      scope, streaming_allowed, lyrics_allowed, territories, valid_from, created_by)
    values (s1, 'Artist One', 'artist', 'direct_artist_licence', 'audio', true, true,
            '{MZ,ZW,ZA}', current_date - 1, c_artist1) returning id into lic1;
  insert into public.music_licences (song_id, rights_holder_name, rights_holder_type, permission_source,
      scope, streaming_allowed, lyrics_allowed, worldwide, valid_from, created_by)
    values (s2, 'Artist One', 'artist', 'direct_artist_licence', 'audio', true, false, true,
            current_date - 1, c_artist1) returning id into lic2;

  -- ---------------------------------------------------------------------
  -- T01: publishing with a pending licence is refused by the database
  -- ---------------------------------------------------------------------
  begin
    update public.songs set status = 'published', published_at = now() where id = s1;
    fails := fails || 'T01 publish without verified licence was allowed; ';
  exception when others then passes := passes + 1;
  end;

  -- Verify the licences as an admin (service role)
  update public.music_licences
     set status = 'verified', verified_by = c_admin, verified_at = now(), worldwide = false
   where id = lic1;
  update public.music_licences
     set status = 'verified', verified_by = c_admin, verified_at = now()
   where id = lic2;

  -- Audio is cleared through the registry (0011, 0012): both the recording and the composition.
  insert into public.rights_holders (kind, legal_name, artist_id) values ('person', 'Artist One', a1) returning id into hold;
  for k in 1..2 loop
    insert into public.recordings (title) values ('Rec ' || k) returning id into rec;
    insert into public.compositions (title) values ('Comp ' || k) returning id into comp;
    insert into public.recording_compositions (recording_id, composition_id) values (rec, comp);
    update public.songs set recording_id = rec where id = case k when 1 then s1 else s2 end;
    insert into public.ownership_splits (recording_id, right_type, rights_holder_id, share_percent) values (rec, 'master', hold, 100), (rec, 'performer', hold, 100);
    insert into public.ownership_splits (composition_id, right_type, rights_holder_id, share_percent) values (comp, 'composition', hold, 100);
    for sp in select id from public.ownership_splits where recording_id = rec or composition_id = comp loop
      insert into public.rights_evidence (ownership_split_id, kind, summary, source_url) values (sp, 'ownership_declaration', 'Test declaration', 'https://example.test');
      update public.ownership_splits set status = 'verified', verified_by = c_admin where id = sp;
    end loop;
    insert into public.licence_agreements (reference, licensor_id, agreement_type, financial_model, worldwide, starts_on)
      values ('TEST-' || k, hold, 'direct_artist', 'none', k = 2, current_date - 1) returning id into lic_bad;
    insert into public.rights_evidence (agreement_id, kind, summary, source_url) values (lic_bad, 'signed_agreement', 'Test agreement', 'https://example.test');
    if k = 1 then
      ag1 := lic_bad;
      insert into public.licence_territories (agreement_id, country_code) values (ag1, 'MZ'), (ag1, 'ZW'), (ag1, 'ZA');
    else ag2 := lic_bad; end if;
    update public.licence_agreements set status = 'verified', verified_by = c_admin where id = lic_bad;
    insert into public.track_rights (agreement_id, recording_id, right_type, streaming, reproduction, status, verified_by)
      values (lic_bad, rec, 'master', true, true, 'verified', c_admin), (lic_bad, rec, 'performer', true, true, 'verified', c_admin);
    insert into public.track_rights (agreement_id, composition_id, right_type, streaming, reproduction, status, verified_by)
      values (lic_bad, comp, 'composition', true, true, 'verified', c_admin);
  end loop;

  update public.songs set status = 'published', published_at = now() where id = s1;
  update public.songs set status = 'published', published_at = now() where id = s2;
  passes := passes + 1; -- T02: publish succeeds with a verified licence

  -- ---------------------------------------------------------------------
  -- T03-T04: territory and offline rules
  -- ---------------------------------------------------------------------
  if public.can_stream(s1, 'MZ', 'stream') then passes := passes + 1;
  else fails := fails || 'T03 MZ should stream; '; end if;

  if not public.can_stream(s1, 'NG', 'stream') then passes := passes + 1;
  else fails := fails || 'T03b NG not in territories but allowed; '; end if;

  if not public.can_stream(s1, 'MZ', 'offline') then passes := passes + 1;
  else fails := fails || 'T04 offline allowed without offline_allowed; '; end if;

  update public.track_rights set offline_download = true where agreement_id = ag1;
  if public.can_stream(s1, 'MZ', 'offline') then passes := passes + 1;
  else fails := fails || 'T04b offline should be allowed once granted; '; end if;

  -- Excluded territory overrides inclusion
  update public.licence_territories set allowed = false where agreement_id = ag1 and country_code = 'ZW';
  if not public.can_stream(s1, 'ZW', 'stream') then passes := passes + 1;
  else fails := fails || 'T05 excluded territory still allowed; '; end if;

  -- ---------------------------------------------------------------------
  -- T06: unknown territory codes are rejected
  -- ---------------------------------------------------------------------
  begin
    insert into public.music_licences (song_id, rights_holder_name, rights_holder_type, permission_source,
        scope, streaming_allowed, territories, valid_from, created_by)
      values (s_draft, 'X', 'other', 'direct_artist_licence', 'audio', true, '{XX}',
              current_date, c_artist1);
    fails := fails || 'T06 unknown territory accepted; ';
  exception when others then passes := passes + 1;
  end;

  -- ---------------------------------------------------------------------
  -- T07-T10: client writes to rights decisions and catalogue status
  -- ---------------------------------------------------------------------
  perform set_config('request.jwt.claims', json_build_object('sub', c_artist1, 'role', 'authenticated')::text, true);
  set local role authenticated;

  begin
    update public.music_licences set status = 'verified' where id = lic1;
    fails := fails || 'T07 artist verified own licence; ';
  exception when others then passes := passes + 1;
  end;

  begin
    insert into public.music_licences (song_id, rights_holder_name, rights_holder_type, permission_source,
        scope, streaming_allowed, worldwide, valid_from, created_by, status)
      values (s2, 'Self', 'artist', 'direct_artist_licence', 'audio', true, true,
              current_date, c_artist1, 'verified');
    fails := fails || 'T08 artist inserted a verified licence; ';
  exception when others then passes := passes + 1;
  end;

  begin
    update public.songs set status = 'published' where id = s_draft;
    fails := fails || 'T09 artist set song status; ';
  exception when others then passes := passes + 1;
  end;

  begin
    select document_key into val from public.music_licences where id = lic1;
    fails := fails || 'T10 artist read document_key; ';
  exception when others then passes := passes + 1;
  end;

  -- T11: an owner can submit a new pending licence for their own song
  begin
    insert into public.music_licences (song_id, rights_holder_name, rights_holder_type, permission_source,
        scope, streaming_allowed, worldwide, valid_from, created_by)
      values (s_draft, 'Artist One', 'artist', 'direct_artist_licence', 'audio', true, true,
              current_date, c_artist1);
    passes := passes + 1;
  exception when others then fails := fails || 'T11 owner could not submit a pending licence; ';
  end;

  -- ---------------------------------------------------------------------
  -- T12-T13: artist isolation
  -- ---------------------------------------------------------------------
  select count(*) into cnt from public.songs where id = s_draft;
  if cnt = 1 then passes := passes + 1;
  else fails := fails || 'T12 owner cannot see own draft; '; end if;

  perform set_config('request.jwt.claims', json_build_object('sub', c_artist2, 'role', 'authenticated')::text, true);
  select count(*) into cnt from public.songs where id = s_draft;
  if cnt = 0 then passes := passes + 1;
  else fails := fails || 'T13 another artist can see a draft; '; end if;

  begin
    insert into public.music_licences (song_id, rights_holder_name, rights_holder_type, permission_source,
        scope, streaming_allowed, worldwide, valid_from, created_by)
      values (s1, 'Hijack', 'other', 'direct_artist_licence', 'audio', true, true,
              current_date, c_artist2);
    fails := fails || 'T14 artist2 added a licence to artist1 song; ';
  exception when others then passes := passes + 1;
  end;

  -- ---------------------------------------------------------------------
  -- T15-T17: listener and role protections
  -- ---------------------------------------------------------------------
  perform set_config('request.jwt.claims', json_build_object('sub', c_listener, 'role', 'authenticated')::text, true);

  begin
    insert into public.user_roles (user_id, role) values (c_listener, 'admin');
    fails := fails || 'T15 listener granted admin; ';
  exception when others then passes := passes + 1;
  end;

  begin
    update public.profiles set deleted_at = now() where id = c_listener;
    fails := fails || 'T16 listener set deleted_at; ';
  exception when others then passes := passes + 1;
  end;

  begin
    select count(*) into cnt from public.user_roles where user_id = c_artist1;
    if cnt = 0 then passes := passes + 1;
    else fails := fails || 'T17 listener can read another user''s roles; '; end if;
  exception when others then passes := passes + 1;
  end;

  -- ---------------------------------------------------------------------
  -- T18: song_media is never readable by clients
  -- ---------------------------------------------------------------------
  reset role;
  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
  insert into public.song_media (song_id, audio_published_key) values (s1, 'secret/path/master.wav');

  perform set_config('request.jwt.claims', json_build_object('sub', c_artist1, 'role', 'authenticated')::text, true);
  set local role authenticated;
  begin
    select count(*) into cnt from public.song_media;
    fails := fails || 'T18 owner read song_media; ';
  exception when others then passes := passes + 1;
  end;
  reset role;

  -- ---------------------------------------------------------------------
  -- T19-T22: anonymous visitors use only the public views
  -- ---------------------------------------------------------------------
  perform set_config('request.jwt.claims', '{"role":"anon"}', true);
  set local role anon;

  -- T19: anonymous users see published songs only (column-limited, row-filtered)
  select count(*) into cnt from public.songs where status <> 'published';
  if cnt = 0 then passes := passes + 1;
  else fails := fails || 'T19 anon can read unpublished songs; '; end if;

  select count(*) into cnt from public.public_songs where id = s1;
  if cnt = 1 then passes := passes + 1;
  else fails := fails || 'T20 published song missing from public_songs; '; end if;

  select count(*) into cnt from public.public_songs where id = s_draft;
  if cnt = 0 then passes := passes + 1;
  else fails := fails || 'T21 draft leaked into public_songs; '; end if;

  begin
    select count(*) into cnt from public.song_media;
    fails := fails || 'T22 anon read song_media; ';
  exception when others then passes := passes + 1;
  end;
  reset role;

  -- ---------------------------------------------------------------------
  -- T23: revocation takes a song down at once
  -- ---------------------------------------------------------------------
  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
  update public.licence_agreements set status = 'terminated' where id = ag2;
  select status into val from public.songs where id = s2;
  if val = 'taken_down' then passes := passes + 1;
  else fails := fails || 'T23 revoked licence did not take song down (status ' || val || '); '; end if;

  if not public.can_stream(s2, 'MZ', 'stream') then passes := passes + 1;
  else fails := fails || 'T23b revoked song still streams; '; end if;

  -- ---------------------------------------------------------------------
  -- T24-T26: lyrics need a licence that allows lyrics
  -- ---------------------------------------------------------------------
  insert into public.lyrics (song_id, language_iso_639_3, body, licence_id, status)
    values (s1, 'sna', 'Test lyric line', lic1, 'verified');
  passes := passes + 1; -- T24

  begin
    insert into public.lyrics (song_id, language_iso_639_3, body, licence_id, status)
      values (s2, 'eng', 'Should be refused', lic2, 'verified');
    fails := fails || 'T25 lyrics accepted without lyrics_allowed; ';
  exception when others then passes := passes + 1;
  end;

  perform set_config('request.jwt.claims', '{"role":"anon"}', true);
  set local role anon;
  select count(*) into cnt from public.public_lyrics where song_id = s1;
  if cnt = 1 then passes := passes + 1;
  else fails := fails || 'T26 permitted lyrics not public; '; end if;
  reset role;

  -- ---------------------------------------------------------------------
  -- T27-T29: artwork is hidden until its own licence is verified
  -- ---------------------------------------------------------------------
  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
  update public.albums set status = 'published' where id = alb1;

  insert into public.music_licences (album_id, rights_holder_name, rights_holder_type, permission_source,
      scope, worldwide, valid_from, created_by)
    values (alb1, 'Artist One', 'artist', 'direct_artist_licence', 'artwork', true,
            current_date - 1, c_artist1) returning id into lic_art;
  insert into public.album_artwork (album_id, kind, key, licence_id)
    values (alb1, 'cover', 'artwork/album-one-cover.jpg', lic_art);

  perform set_config('request.jwt.claims', '{"role":"anon"}', true);
  set local role anon;
  select cover_key into val from public.public_albums where id = alb1;
  if val is null then passes := passes + 1;
  else fails := fails || 'T27 artwork shown before licence verified; '; end if;
  reset role;

  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
  update public.music_licences
     set status = 'verified', verified_by = c_admin, verified_at = now()
   where id = lic_art;

  perform set_config('request.jwt.claims', '{"role":"anon"}', true);
  set local role anon;
  select cover_key into val from public.public_albums where id = alb1;
  if val = 'artwork/album-one-cover.jpg' then passes := passes + 1;
  else fails := fails || 'T28 verified artwork not shown; '; end if;
  reset role;

  -- T29: artwork cannot be linked to a licence for a different album
  begin
    insert into public.album_artwork (album_id, kind, key, licence_id)
      values (alb2, 'cover', 'artwork/wrong.jpg', lic_art);
    fails := fails || 'T29 artwork linked to another album''s licence; ';
  exception when others then passes := passes + 1;
  end;

  -- ---------------------------------------------------------------------
  -- T30-T31: library privacy
  -- ---------------------------------------------------------------------
  insert into public.listening_history (user_id, song_id, ms_played)
    values (c_artist1, s1, 1000);

  perform set_config('request.jwt.claims', json_build_object('sub', c_listener, 'role', 'authenticated')::text, true);
  set local role authenticated;
  select count(*) into cnt from public.listening_history where user_id = c_artist1;
  if cnt = 0 then passes := passes + 1;
  else fails := fails || 'T30 listener read another user''s history; '; end if;
  reset role;

  -- T31: append-only audit log cannot be altered, even by the service role
  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
  insert into public.admin_audit_log (actor_id, action, entity, entity_id)
    values (c_admin, 'test.action', 'songs', s1);
  begin
    update public.admin_audit_log set action = 'tampered';
    fails := fails || 'T31 audit log was modified; ';
  exception when others then passes := passes + 1;
  end;

  -- ---------------------------------------------------------------------
  -- T32: a new auth user gets a profile and the listener role automatically
  -- ---------------------------------------------------------------------
  select count(*) into cnt from public.profiles p
    join public.user_roles r on r.user_id = p.id and r.role = 'listener'
    where p.id = c_listener;
  if cnt = 1 then passes := passes + 1;
  else fails := fails || 'T32 profile or listener role missing after sign-up; '; end if;

  -- =========================================================================
  -- =========================================================================
  -- M2 · Role administration, account deletion and hardened views
  -- =========================================================================
  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);

  -- T33: an admin can grant a role
  perform public.admin_set_role(c_admin, c_listener, 'moderator', true);
  select count(*) into cnt from public.user_roles where user_id = c_listener and role = 'moderator';
  if cnt = 1 then passes := passes + 1;
  else fails := fails || 'T33 admin could not grant moderator; '; end if;

  -- T34: role grants are written to the audit log
  select count(*) into cnt from public.admin_audit_log
    where action = 'role.grant' and actor_id = c_admin and entity_id = c_listener;
  if cnt >= 1 then passes := passes + 1;
  else fails := fails || 'T34 role grant not audited; '; end if;

  -- T35: a moderator cannot grant admin
  begin
    perform public.admin_set_role(c_listener, c_artist2, 'admin', true);
    fails := fails || 'T35 moderator granted admin; ';
  exception when others then passes := passes + 1;
  end;

  -- T36: authenticated clients cannot call role administration directly
  perform set_config('request.jwt.claims', json_build_object('sub', c_admin, 'role', 'authenticated')::text, true);
  set local role authenticated;
  begin
    perform public.admin_set_role(c_admin, c_listener, 'listener', true);
    fails := fails || 'T36 authenticated client called admin_set_role; ';
  exception when others then passes := passes + 1;
  end;
  reset role;

  -- T37: unknown roles are rejected
  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
  begin
    perform public.admin_set_role(c_admin, c_listener, 'superuser', true);
    fails := fails || 'T37 unknown role accepted; ';
  exception when others then passes := passes + 1;
  end;

  -- T38: the last admin cannot be removed
  delete from public.user_roles where role = 'admin' and user_id <> c_admin;
  begin
    perform public.admin_set_role(c_admin, c_admin, 'admin', false);
    fails := fails || 'T38 last admin was removed; ';
  exception when others then passes := passes + 1;
  end;

  -- T39: an artist who owns an artist profile cannot be deleted until ownership is transferred
  begin
    perform public.admin_prepare_account_deletion(c_artist1);
    fails := fails || 'T39 artist owner deletion was allowed; ';
  exception when others then passes := passes + 1;
  end;

  -- T40: a listener passes the deletion pre-check, which is audited
  begin
    perform public.admin_prepare_account_deletion(c_listener);
    select count(*) into cnt from public.admin_audit_log
      where action = 'account.deletion_started' and entity_id = c_listener;
    if cnt = 1 then passes := passes + 1;
    else fails := fails || 'T40 deletion pre-check not audited; '; end if;
  exception when others then fails := fails || 'T40 listener deletion pre-check failed; ';
  end;

  -- T41: staff can read all roles
  perform set_config('request.jwt.claims', json_build_object('sub', c_admin, 'role', 'authenticated')::text, true);
  set local role authenticated;
  select count(*) into cnt from public.user_roles where user_id = c_artist1;
  reset role;
  if cnt >= 1 then passes := passes + 1;
  else fails := fails || 'T41 admin cannot read roles; '; end if;

  -- T42: anonymous users cannot execute the artwork helper
  perform set_config('request.jwt.claims', '{"role":"anon"}', true);
  set local role anon;
  begin
    perform public.can_show_artwork(alb1, now());
    fails := fails || 'T42 anon executed can_show_artwork; ';
  exception when others then passes := passes + 1;
  end;

  -- T43: anonymous users never see unpublished albums
  select count(*) into cnt from public.public_albums where id = alb2;
  if cnt = 0 then passes := passes + 1;
  else fails := fails || 'T43 draft album visible to anon; '; end if;
  reset role;

  -- T44: anonymous users cannot read non-public profile columns
  perform set_config('request.jwt.claims', '{"role":"anon"}', true);
  set local role anon;
  begin
    select count(*) into cnt from public.profiles where deleted_at is null;
    fails := fails || 'T44 anon read profiles.deleted_at; ';
  exception when others then passes := passes + 1;
  end;
  reset role;

  -- T45: a suspended artist cannot be seen through the public artist view
  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
  update public.artists set status = 'suspended' where id = a2;
  perform set_config('request.jwt.claims', '{"role":"anon"}', true);
  set local role anon;
  select count(*) into cnt from public.public_artists where id = a2;
  if cnt = 0 then passes := passes + 1;
  else fails := fails || 'T45 suspended artist visible publicly; '; end if;
  reset role;

  -- RESULT: always rolls back
  -- =========================================================================
  if fails = '' then
    raise exception 'RESULT: % checks passed, 0 failed (transaction rolled back)', passes;
  else
    raise exception 'RESULT: % passed; FAILURES: %', passes, fails;
  end if;
end
$$;
