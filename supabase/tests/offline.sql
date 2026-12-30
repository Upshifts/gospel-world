-- BARAK · Rights Phase 5 · Offline listening tests. Always rolls back.
do $$
declare
  adm constant uuid := '44444444-4444-4444-4444-444444444444'; u1 constant uuid := '11111111-1111-1111-1111-111111111111'; u2 constant uuid := '22222222-2222-2222-2222-222222222222';
  a uuid; s uuid; s2 uuid; rec uuid; comp uuid; pd uuid; ag uuid; x uuid; tr uuid; d1 uuid; d2 uuid; d3 uuid; d4 uuid; l uuid; r jsonb; n int; val text; k text; passes int := 0; fails text := ''; ms bigint;
begin
  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
  insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, created_at, updated_at)
    select u, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', e || '@test.invalid', '{}', now(), now() from (values (adm, 'adm8'), (u1, 'l18'), (u2, 'l28')) v(u, e);
  insert into public.user_roles (user_id, role) values (adm, 'admin');
  insert into public.artists (slug, stage_name, status, verified_at) values ('off-a', 'Off', 'verified', now()) returning id into a;
  insert into public.rights_holders (kind, legal_name) values ('label', 'Off Label') returning id into pd;
  insert into public.licence_agreements (reference, licensor_id, agreement_type, financial_model, starts_on) values ('OFF-1', pd, 'label', 'none', current_date - 5) returning id into ag;
  insert into public.licence_territories (agreement_id, country_code) values (ag, 'MZ'), (ag, 'ZW');
  insert into public.rights_evidence (agreement_id, kind, summary, source_url) values (ag, 'signed_agreement', 'Signed agreement', 'https://example.test');
  update public.licence_agreements set status = 'verified', verified_by = adm where id = ag;
  for n in 1..2 loop
    insert into public.recordings (title) values ('OR') returning id into rec; insert into public.compositions (title) values ('OC') returning id into comp;
    insert into public.recording_compositions values (rec, comp, 1);
    insert into public.songs (primary_artist_id, title, duration_ms, recording_id) values (a, 'Off ' || n, 180000, rec) returning id into x;
    if n = 1 then s := x; else s2 := x; end if;
    insert into public.song_media (song_id, audio_published_key, variants) values (x, 'k', '[{"size_bytes":1000,"sha256":"ab"}]');
    foreach k in array array['master', 'performer', 'composition'] loop
      insert into public.ownership_splits (recording_id, composition_id, right_type, rights_holder_id, share_percent) values (case when k <> 'composition' then rec end, case when k = 'composition' then comp end, k, pd, 100) returning id into x;
      insert into public.rights_evidence (ownership_split_id, kind, summary, source_url) values (x, 'other', 'Evidence for test', 'https://example.test');
      update public.ownership_splits set status = 'verified', verified_by = adm where id = x;
      insert into public.track_rights (agreement_id, recording_id, composition_id, right_type, streaming, reproduction, offline_download, status, verified_by)
        values (ag, case when k <> 'composition' then rec end, case when k = 'composition' then comp end, k, true, true, n = 1 or k <> 'composition', 'verified', adm) returning id into x;
      if n = 1 and k = 'master' then tr := x; end if;
    end loop;
  end loop;
  update public.songs set status = 'published', published_at = now() where id in (s, s2);
  d1 := public.offline_add_phone(u1, 'One', repeat('1', 64)); d2 := public.offline_add_phone(u1, '', repeat('2', 64)); d4 := public.offline_add_phone(u2, 'Other', repeat('4', 64));

  r := public.offline_issue(d1, s, 'MZ');
  if r ? 'licence' and (r->>'expires')::timestamptz > now() + interval '29 days' and (r->>'recheck')::timestamptz < now() + interval '8 days' and r->>'sha256' = 'ab' then passes := passes + 1; else fails := fails || 'O01 ' || r::text; end if;
  l := (r->>'licence')::uuid;
  if public.offline_issue(d1, s, 'GB')->>'error' = 'territory' then passes := passes + 1; else fails := fails || 'O02; '; end if;
  if public.offline_issue(d1, s, null)->>'error' is not null then passes := passes + 1; else fails := fails || 'O03 unknown country; '; end if;
  -- one right without offline permission is enough to refuse
  if public.offline_issue(d1, s2, 'MZ')->>'error' = 'not_allowed' and public.can_stream(s2, 'MZ', 'stream') then passes := passes + 1; else fails := fails || 'O04; '; end if;
  if (public.offline_issue(d1, s, 'MZ')->>'licence')::uuid = l then passes := passes + 1; else fails := fails || 'O05 second licence for the same phone; '; end if;
  if (select public.keepable(x1) from public.songs x1 where id = s) and not (select public.keepable(x1) from public.songs x1 where id = s2) then passes := passes + 1; else fails := fails || 'O06; '; end if;
  if (select count(*) from public.offline_plays) = 0 and (select count(*) from public.stream_events) = 0 then passes := passes + 1; else fails := fails || 'O07 keeping counted as a play; '; end if;

  -- stricter rules on one permission win
  insert into public.offline_download_permissions (track_right_id, expires_after_days, max_devices, recheck_every_days, separate_fee) values (tr, 10, 1, 3, true);
  if public.offline_issue(d2, s, 'MZ')->>'error' = 'phones' then passes := passes + 1; else fails := fails || 'O08 phone limit; '; end if;
  r := public.offline_issue(d4, s, 'MZ');
  if (r->>'expires')::timestamptz < now() + interval '11 days' and (select fee_applies from public.downloads where id = (r->>'licence')::uuid) then passes := passes + 1; else fails := fails || 'O09 ' || r::text; end if;
  update public.licence_agreements set ends_on = current_date + 1 where id = ag;
  if (public.offline_issue(d4, s, 'MZ')->>'expires')::timestamptz <= (current_date + 2)::timestamp at time zone 'UTC' then passes := passes + 1; else fails := fails || 'O10 outlives the agreement ' || '; '; end if;
  update public.licence_agreements set ends_on = null where id = ag;

  -- checking in
  r := public.offline_check(d1, 'MZ', array[s, s2]);
  if r->'songs' @> jsonb_build_array(jsonb_build_object('song', s, 'state', 'keep'), jsonb_build_object('song', s2, 'state', 'remove')) then passes := passes + 1; else fails := fails || 'O11 ' || r::text; end if;
  if public.offline_check(d1, 'GB', array[s])->'songs'->0->>'state' = 'pause' and (select revoked_at from public.downloads where id = l) is null then passes := passes + 1; else fails := fails || 'O12; '; end if;

  -- plays
  update public.downloads set licence_issued_at = now() - interval '2 days' where id = l; ms := (extract(epoch from now()) * 1000)::bigint;
  n := public.offline_record(d1, jsonb_build_array(
    jsonb_build_object('id', '00000000-0000-4000-8000-000000000001', 'song', s, 'started', ms - 9000000, 'ms', 170000),
    jsonb_build_object('id', '00000000-0000-4000-8000-000000000001', 'song', s, 'started', ms - 9000000, 'ms', 170000),
    jsonb_build_object('id', '00000000-0000-4000-8000-000000000002', 'song', s, 'started', ms - 8950000, 'ms', 170000),
    jsonb_build_object('id', '00000000-0000-4000-8000-000000000003', 'song', s, 'started', ms - 7000000, 'ms', 12000),
    jsonb_build_object('id', '00000000-0000-4000-8000-000000000004', 'song', s, 'started', ms + 9000000, 'ms', 60000),
    jsonb_build_object('id', '00000000-0000-4000-8000-000000000005', 'song', s, 'started', ms - 6000000, 'ms', 900000),
    jsonb_build_object('id', '00000000-0000-4000-8000-000000000006', 'song', s, 'started', ms - 864000000, 'ms', 60000),
    jsonb_build_object('id', '00000000-0000-4000-8000-000000000007', 'song', s2, 'started', ms - 5000000, 'ms', 60000),
    jsonb_build_object('id', 'junk', 'song', s, 'started', ms, 'ms', 60000)));
  select string_agg(coalesce(reason, 'ok'), ',' order by id) into val from public.offline_plays where device_id = d1;
  if n = 7 and val = 'ok,overlaps another play,too short,in the future,longer than the song,no licence,no licence' then passes := passes + 1; else fails := fails || 'O13 ' || n || ' ' || coalesce(val, '') || '; '; end if;

  -- a dispute pauses, a takedown removes, everywhere, at the next check
  insert into public.copyright_claims (recording_id, claim_type, claimant_name, description) select recording_id, 'ownership_dispute', 'X', 'Disputed in a test' from public.songs where id = s returning id into x;
  if public.offline_check(d1, 'MZ', array[s])->'songs'->0->>'state' = 'pause' then passes := passes + 1; else fails := fails || 'O14; '; end if;
  update public.copyright_claims set status = 'dismissed', resolution = 'none', resolved_by = adm, resolved_at = now() where id = x;
  if public.offline_check(d1, 'MZ', array[s])->'songs'->0->>'state' = 'keep' then passes := passes + 1; else fails := fails || 'O15; '; end if;
  update public.songs set status = 'withdrawn' where id = s;
  r := public.offline_check(d1, 'MZ', array[s]);
  if r->'songs'->0->>'state' = 'remove' and (select revoked_reason from public.downloads where id = l) = 'rejected' then passes := passes + 1; else fails := fails || 'O16; '; end if;
  update public.songs set status = 'published' where id = s;

  -- phones
  perform public.offline_issue(d1, s, 'MZ'); update public.listener_devices set last_seen_at = now() - interval '9 days' where id = d1;
  d3 := public.offline_add_phone(u1, 'Three', repeat('3', 64)); perform public.offline_add_phone(u1, 'Four', repeat('5', 64));
  if (select revoked_at from public.listener_devices where id = d1) is not null and public.offline_check(d1, 'MZ', array[s])->>'error' = 'signin' and public.offline_issue(d1, s, 'MZ')->>'error' = 'signin'
     and (select count(*) from public.listener_devices where user_id = u1 and revoked_at is null) = 3 then passes := passes + 1; else fails := fails || 'O17 oldest phone; '; end if;
  perform public.offline_drop_phone(u1, d4);
  if (select revoked_at from public.listener_devices where id = d4) is null then passes := passes + 1; else fails := fails || 'O18 dropped another person''s phone; '; end if;
  if public.offline_attempt('k', 'login', 2) and public.offline_attempt('k', 'login', 2) and not public.offline_attempt('k', 'login', 2) then passes := passes + 1; else fails := fails || 'O19; '; end if;

  -- who may call what
  perform set_config('request.jwt.claims', json_build_object('sub', u2, 'role', 'authenticated')::text, true); set local role authenticated;
  begin perform public.offline_issue(d4, s, 'MZ'); fails := fails || 'O20; '; exception when others then passes := passes + 1; end;
  begin select count(*) into n from public.listener_devices; fails := fails || 'O21; '; exception when others then passes := passes + 1; end;
  begin select count(*) into n from public.downloads; fails := fails || 'O22; '; exception when others then passes := passes + 1; end;
  select count(*) into n from public.offline_plays; if n = 0 then passes := passes + 1; else fails := fails || 'O23; '; end if;
  begin perform public.admin_find_listener('l28@test.invalid'); fails := fails || 'O24; '; exception when others then passes := passes + 1; end;
  update public.offline_settings set max_devices = 10; get diagnostics n = row_count; if n = 0 then passes := passes + 1; else fails := fails || 'O25; '; end if;
  reset role; perform set_config('request.jwt.claims', json_build_object('sub', adm, 'role', 'authenticated')::text, true); set local role authenticated;
  if public.admin_find_listener('L28@test.invalid')->>'phones' = '1' then passes := passes + 1; else fails := fails || 'O26; '; end if;
  perform public.admin_stop_phones(u2);
  -- a listener invited as an artist keeps the account
  x := public.admin_create_invite(repeat('9', 64), 'artist', 'l28@test.invalid', 'Now An Artist', 'MZ');
  reset role;
  if public.offline_check(d4, 'MZ', array[s])->>'error' = 'signin' then passes := passes + 1; else fails := fails || 'O27; '; end if;
  if (select kind || ',' || upgrade_kind from public.portal_invites where id = x) = 'password,artist' then passes := passes + 1; else fails := fails || 'O28; '; end if;
  insert into auth.sessions (id, user_id, created_at, updated_at) values (gen_random_uuid(), u2, now(), now());
  update public.portal_invites set used_at = now() where id = x;
  if exists (select 1 from public.artists where owner_profile_id = u2 and stage_name = 'Now An Artist') and not exists (select 1 from auth.sessions where user_id = u2) and exists (select 1 from public.user_roles where user_id = u2 and role = 'artist') then passes := passes + 1; else fails := fails || 'O29; '; end if;
  raise exception 'RESULT: % passed; FAILURES: %', passes, coalesce(nullif(fails, ''), 'none');
end
$$;
