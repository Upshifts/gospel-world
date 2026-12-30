-- BARAK · Rights Phase 4 · Portal and review queue tests. Always rolls back.
do $$
declare
  adm constant uuid := '44444444-4444-4444-4444-444444444444'; a1 constant uuid := '11111111-1111-1111-1111-111111111111';
  lab constant uuid := '22222222-2222-2222-2222-222222222222'; lis constant uuid := '33333333-3333-3333-3333-333333333333';
  inv uuid; art uuid; la uuid; s uuid; s2 uuid; s3 uuid; song uuid; song3 uuid; me jsonb; val text; cnt int; passes int := 0; fails text := ''; cl uuid;
  ok constant jsonb := '{"listened":"true","owner":"true","writers":"true","performers":"true"}';
  base jsonb := '{"title":"New Song","album":"First Album","language":"sna","genre":"worship-praise","isrc":"ZW-A01-26-00001","master":{"owner":"Tendai M","controlled":true,"year":"2026"},
    "song":{"kind":"own","writers":[{"name":"Tendai M","role":"both","share":100,"controlled":true}]},"performers":[{"name":"Tendai M","role":"performer","agreed":true}],"worldwide":false,"territories":["MZ","ZW","XX"],"offline":false,"payment":"free"}';
begin
  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
  insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, created_at, updated_at)
    select u, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', e || '@test.invalid', '{}', now(), now() from (values (adm, 'adm9'), (a1, 'a19'), (lab, 'lab9'), (lis, 'lis9')) v(u, e);
  insert into public.user_roles (user_id, role) values (adm, 'admin');

  -- P01-05 invitations
  perform set_config('request.jwt.claims', json_build_object('sub', lis, 'role', 'authenticated')::text, true); set local role authenticated;
  begin perform public.admin_create_invite(repeat('a', 64), 'artist', 'x@y.zz', 'X', 'ZW'); fails := fails || 'P01; '; exception when others then passes := passes + 1; end;
  begin perform public.admin_portal(); fails := fails || 'P02; '; exception when others then passes := passes + 1; end;
  begin perform public.portal_save_song(base); fails := fails || 'P03 listener saved; '; exception when others then passes := passes + 1; end;
  begin select count(*) into cnt from public.portal_invites; fails := fails || 'P04 invites readable; '; exception when others then passes := passes + 1; end;
  begin perform public.portal_finish_invite(gen_random_uuid(), lis); fails := fails || 'P05 self join; '; exception when others then passes := passes + 1; end;
  reset role; perform set_config('request.jwt.claims', json_build_object('sub', adm, 'role', 'authenticated')::text, true); set local role authenticated;
  inv := public.admin_create_invite(repeat('b', 64), 'artist', 'New@Test.invalid', 'Tendai M', 'ZW');
  perform public.admin_create_invite(repeat('c', 64), 'artist', 'new@test.invalid', 'Tendai M', 'ZW');
  begin perform public.admin_create_invite(repeat('d', 64), 'password', '', '', null, null, adm); fails := fails || 'P06 admin password link; '; exception when others then passes := passes + 1; end;
  begin perform public.admin_create_invite(repeat('e', 64), 'artist', 'adm9@test.invalid', 'Dup', 'ZW'); fails := fails || 'P07 invite for a staff account; '; exception when others then passes := passes + 1; end;
  reset role;
  select count(*) into cnt from public.portal_invites where expires_at > now(); if cnt = 1 then passes := passes + 1; else fails := fails || 'P08 old link still works; '; end if;
  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
  perform public.portal_finish_invite(inv, a1);
  insert into public.portal_invites (code_hash, kind, email, name, country_code) values (repeat('f', 64), 'label', 'l@t.zz', 'Hope Records', 'ZA') returning id into inv;
  perform public.portal_finish_invite(inv, lab);

  -- P09-20 an artist prepares a song
  perform set_config('request.jwt.claims', json_build_object('sub', a1, 'role', 'authenticated')::text, true); set local role authenticated;
  me := public.portal_me(); art := (me->'artists'->0->>'id')::uuid;
  if jsonb_array_length(me->'artists') = 1 and not (me->>'admin')::boolean then passes := passes + 1; else fails := fails || 'P09; '; end if;
  base := base || jsonb_build_object('artist_id', art);
  s := public.portal_save_song(base);
  me := public.portal_me()->'songs'->0; song := (me->>'song_id')::uuid;
  if me->'gaps' = '["audio"]' and me->'details'->'territories' = '["MZ", "ZW"]' and me->>'isrc' = 'ZWA012600001' then passes := passes + 1; else fails := fails || 'P10 ' || me::text; end if;
  begin perform public.portal_submit_song(s, 'Tendai M', '2026-12'); fails := fails || 'P11 sent without audio; '; exception when others then passes := passes + 1; end;
  begin perform public.portal_save_artist('{"name":"Second"}'); fails := fails || 'P12 artist made another artist; '; exception when others then passes := passes + 1; end;
  begin perform public.admin_approve_song(s, ok); fails := fails || 'P13 self approved; '; exception when others then passes := passes + 1; end;
  begin update public.submissions set status = 'approved' where id = s; get diagnostics cnt = row_count; if cnt = 0 then passes := passes + 1; else fails := fails || 'P14; '; end if; exception when others then passes := passes + 1; end;
  begin insert into public.submission_documents (submission_id, kind, file_name, storage_key, mime, size_bytes, sha256, uploaded_by) values (s, 'other', 'a', 'a', 'image/png', 1, repeat('a', 64), a1); fails := fails || 'P15 forged document; '; exception when others then passes := passes + 1; end;
  perform public.portal_save_song(base || '{"payment":"royalty","samples":true,"song":{"kind":"cover","writers":[{"name":"Somebody Else","role":"both","share":60,"controlled":false},{"name":"Tendai M","role":"arranger","share":30,"controlled":true}]},"performers":[{"name":"B","role":"performer","agreed":false}],"master":{"owner":"Studio","controlled":false},"territories":[]}', s);
  me := public.portal_me()->'songs'->0->'gaps';
  if me @> '["audio","master_permission","writer_shares","composition_permission","performers_agreed","sample_permission","territories","signed_agreement"]' then passes := passes + 1; else fails := fails || 'P16 ' || me::text; end if;
  perform public.portal_save_song(base, s);
  -- another account cannot touch it
  reset role; perform set_config('request.jwt.claims', json_build_object('sub', lab, 'role', 'authenticated')::text, true); set local role authenticated;
  begin perform public.portal_save_song(base, s); fails := fails || 'P17; '; exception when others then passes := passes + 1; end;
  begin perform public.portal_save_song(base); fails := fails || 'P18 saved under another artist; '; exception when others then passes := passes + 1; end;
  begin perform public.portal_withdraw_song(s); fails := fails || 'P19; '; exception when others then passes := passes + 1; end;
  select count(*) into cnt from public.submissions; if cnt = 0 then passes := passes + 1; else fails := fails || 'P20 other submissions visible; '; end if;
  reset role;

  -- P21-32 review
  insert into public.song_media (song_id, audio_quarantine_key) values (song, 'songs/p.bin'); insert into storage.objects (bucket_id, name) values ('quarantine', 'songs/p.bin');
  perform set_config('request.jwt.claims', json_build_object('sub', a1, 'role', 'authenticated')::text, true); set local role authenticated;
  perform public.portal_submit_song(s, 'Tendai M', '2026-12');
  begin perform public.portal_save_song(base || '{"title":"Swapped"}', s); fails := fails || 'P21 changed after sending; '; exception when others then passes := passes + 1; end;
  reset role; perform set_config('request.jwt.claims', json_build_object('sub', adm, 'role', 'authenticated')::text, true); set local role authenticated;
  if jsonb_array_length(public.admin_portal()->'songs') = 1 then passes := passes + 1; else fails := fails || 'P22; '; end if;
  begin perform public.admin_approve_song(s, ok - 'owner'); fails := fails || 'P23 unchecked; '; exception when others then passes := passes + 1; end;
  begin perform public.admin_approve_song(s, ok); fails := fails || 'P24 approved with no processed audio; '; exception when others then passes := passes + 1; end;
  begin perform public.admin_return_song(s, 'rejected', ''); fails := fails || 'P25 no reason; '; exception when others then passes := passes + 1; end;
  perform public.admin_return_song(s, 'changes_requested', 'Please add the second writer');
  reset role; perform set_config('request.jwt.claims', json_build_object('sub', a1, 'role', 'authenticated')::text, true); set local role authenticated;
  if public.portal_me()->'songs'->0->>'note' like 'Please add%' then passes := passes + 1; else fails := fails || 'P26; '; end if;
  perform public.portal_save_song(base || '{"title":"New Song 2"}', s); perform public.portal_submit_song(s, 'Tendai M', '2026-12');
  reset role; update public.song_media set audio_published_key = 'songs/p.m4a' where song_id = song;
  perform set_config('request.jwt.claims', json_build_object('sub', adm, 'role', 'authenticated')::text, true); set local role authenticated;
  me := public.admin_approve_song(s, ok); reset role;
  if public.evaluate_track(song, 'MZ')->>'decision' = 'APPROVED' and public.evaluate_track(song, 'GB')->>'decision' = 'RESTRICTED_BY_TERRITORY' and public.can_stream(song, 'ZW', 'stream') then passes := passes + 1; else fails := fails || 'P27 ' || public.evaluate_track(song, 'MZ')::text; end if;
  if public.evaluate_track(song, 'MZ', 'offline')->>'decision' = 'REJECTED' then passes := passes + 1; else fails := fails || 'P28; '; end if;
  if (select status from public.artists where id = art) = 'verified' and (select count(*) from public.albums where primary_artist_id = art and status = 'published') = 1 then passes := passes + 1; else fails := fails || 'P29; '; end if;
  if (select count(*) from public.rights_evidence where submission_id = s) >= 4 then passes := passes + 1; else fails := fails || 'P30; '; end if;

  -- P31-33 a dispute from another account does not block until an admin decides
  perform set_config('request.jwt.claims', json_build_object('sub', lab, 'role', 'authenticated')::text, true); set local role authenticated;
  perform public.portal_report(song, 'ownership_dispute', 'This recording belongs to our label'); reset role;
  if public.can_stream(song, 'ZW', 'stream') then passes := passes + 1; else fails := fails || 'P31; '; end if;
  select id into cl from public.copyright_claims where claimant_name = 'Hope Records';
  perform set_config('request.jwt.claims', json_build_object('sub', adm, 'role', 'authenticated')::text, true); perform public.admin_settle_claim(cl, 'pause', '');
  if not public.can_stream(song, 'ZW', 'stream') then passes := passes + 1; else fails := fails || 'P32; '; end if;
  perform public.admin_settle_claim(cl, 'dismiss', 'No proof was given'); if public.can_stream(song, 'ZW', 'stream') then passes := passes + 1; else fails := fails || 'P33; '; end if;

  -- P34-40 a label: own artists only, papers required, shared writers, payment terms
  perform set_config('request.jwt.claims', json_build_object('sub', lab, 'role', 'authenticated')::text, true); set local role authenticated;
  la := public.portal_save_artist('{"name":"Label Singer","country":"ZA"}');
  s3 := public.portal_save_song(base || jsonb_build_object('artist_id', la, 'isrc', '', 'title', 'Shared', 'worldwide', true, 'offline', true, 'payment', 'royalty', 'master', jsonb_build_object('owner', 'Hope Records', 'controlled', true),
    'song', '{"kind":"shared","writers":[{"name":"In House","role":"composer","share":66.667,"controlled":true},{"name":"Outside","role":"lyricist","share":33.333,"publisher":"Big Pub","controlled":false}]}'::jsonb));
  me := public.portal_me()->'songs'->0; song3 := (me->>'song_id')::uuid;
  if me->'gaps' = '["audio", "composition_permission", "signed_agreement"]' then passes := passes + 1; else fails := fails || 'P34 ' || (me->'gaps')::text; end if;
  begin perform public.portal_save_song(base || jsonb_build_object('artist_id', la)); fails := fails || 'P35 same ISRC twice; '; exception when others then passes := passes + 1; end;
  reset role;
  insert into public.song_media (song_id, audio_quarantine_key, audio_published_key) values (song3, 'songs/q.bin', 'songs/q.m4a'); insert into storage.objects (bucket_id, name) values ('quarantine', 'songs/q.bin');
  insert into public.submission_documents (submission_id, kind, file_name, storage_key, mime, size_bytes, sha256, uploaded_by) values (s3, 'signed_agreement', 'a.pdf', 'd/1', 'application/pdf', 10, repeat('a', 64), lab), (s3, 'composition_permission', 'b.pdf', 'd/2', 'application/pdf', 10, repeat('b', 64), lab);
  perform set_config('request.jwt.claims', json_build_object('sub', lab, 'role', 'authenticated')::text, true); set local role authenticated;
  perform public.portal_submit_song(s3, 'Label Boss', '2026-12');
  reset role; perform set_config('request.jwt.claims', json_build_object('sub', adm, 'role', 'authenticated')::text, true); set local role authenticated;
  begin perform public.admin_approve_song(s3, ok); fails := fails || 'P36 no payment terms; '; exception when others then passes := passes + 1; end;
  begin perform public.admin_approve_song(s3, ok, '{"model":"revenue_pool","summary":"Seventy percent of pool share"}'); fails := fails || 'P37 no writer terms; '; exception when others then passes := passes + 1; end;
  perform public.admin_approve_song(s3, ok, '{"model":"revenue_pool","summary":"Seventy percent of pool share","artist_percent":70,"writers_model":"fixed_annual_fee","writers_summary":"Paid once a year"}');
  reset role;
  if public.evaluate_track(song3, null)->>'decision' = 'APPROVED' and public.evaluate_track(song3, 'BR', 'offline')->>'decision' = 'APPROVED' then passes := passes + 1; else fails := fails || 'P38 ' || public.evaluate_track(song3, 'BR', 'offline')::text; end if;
  if (select count(*) from public.licence_agreements where notes = 'From portal submission ' || s3) = 2 then passes := passes + 1; else fails := fails || 'P39; '; end if;
  -- P40 a public name is locked; P41 the owner can withdraw at once
  perform set_config('request.jwt.claims', json_build_object('sub', a1, 'role', 'authenticated')::text, true); set local role authenticated;
  begin perform public.portal_save_artist('{"name":"Famous Name"}', art); fails := fails || 'P40; '; exception when others then passes := passes + 1; end;
  perform public.portal_withdraw_song(s); reset role;
  if not public.can_stream(song, 'ZW', 'stream') then passes := passes + 1; else fails := fails || 'P41; '; end if;
  perform set_config('request.jwt.claims', '{"role":"anon"}', true); set local role anon;
  begin perform public.portal_me(); fails := fails || 'P42; '; exception when others then passes := passes + 1; end;
  begin select count(*) into cnt from public.join_requests; fails := fails || 'P43; '; exception when others then passes := passes + 1; end;
  reset role;
  raise exception 'RESULT: % passed; FAILURES: %', passes, coalesce(nullif(fails, ''), 'none');
end
$$;
