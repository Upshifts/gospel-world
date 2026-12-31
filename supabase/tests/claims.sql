-- BARAK · Rights Phase 8 · Copyright cases, history and reports tests. Always rolls back.
begin;
create function pg_temp.fails(q text, why text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then return sqlerrm like '%' || why || '%'; end $$;
create function pg_temp.file(s uuid, extra jsonb default '{}', sender text default 'x', code text default repeat('a', 64)) returns int language sql as $$
  select public.claim_file(jsonb_build_object('song', s, 'type', 'ownership_dispute', 'name', 'Mary Moyo', 'email', 'Mary@test.invalid', 'role', 'owner', 'honest', true, 'text', 'I recorded this song in Harare in 2019 and never agreed to this.') || extra, sender, code) $$;
create function pg_temp.st(s uuid) returns text language sql security definer as $$ select status || ',' || (public.evaluate_track(id, 'MZ', 'stream')->>'decision') from public.songs where id = s $$;
grant execute on all functions in schema pg_temp to authenticated;
do $$
declare adm constant uuid := '44444444-4444-4444-4444-444444444444'; u1 constant uuid := '11111111-1111-1111-1111-111111111111'; u2 constant uuid := '22222222-2222-2222-2222-222222222222';
  passes int := 0; fails text := ''; h uuid; ag uuid; a1 uuid; a2 uuid; s1 uuid; s2 uuid; rec uuid; comp uuid; x uuid; k text; c1 uuid; c2 uuid; r jsonb; n int; i int; code constant text := repeat('a', 64);
begin
  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
  insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, created_at, updated_at)
    select u, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', e || '@test.invalid', jsonb_build_object('display_name', e), now(), now() from (values (adm, 'adm5'), (u1, 'a15'), (u2, 'a25')) v(u, e);
  insert into public.user_roles (user_id, role) values (adm, 'admin'), (u1, 'artist'), (u2, 'artist');
  insert into public.artists (slug, stage_name, status, verified_at, owner_profile_id) values ('cl-a', 'Case One', 'verified', now(), u1) returning id into a1;
  insert into public.artists (slug, stage_name, status, verified_at, owner_profile_id) values ('cl-b', 'Case Two', 'verified', now(), u2) returning id into a2;
  insert into public.rights_holders (kind, legal_name) values ('label', 'Case Label') returning id into h;
  insert into public.licence_agreements (reference, licensor_id, agreement_type, financial_model, starts_on) values ('CASE-1', h, 'label', 'none', current_date - 5) returning id into ag;
  insert into public.licence_territories (agreement_id, country_code) values (ag, 'MZ'), (ag, 'ZW');
  insert into public.rights_evidence (agreement_id, kind, summary, source_url) values (ag, 'signed_agreement', 'Signed agreement', 'https://example.test');
  update public.licence_agreements set status = 'verified', verified_by = adm where id = ag;
  for i in 1..2 loop
    insert into public.recordings (title) values ('CR') returning id into rec; insert into public.compositions (title) values ('CC') returning id into comp; insert into public.recording_compositions values (rec, comp, 1);
    insert into public.songs (primary_artist_id, title, duration_ms, recording_id) values (case i when 1 then a1 else a2 end, 'Case song ' || i, 180000, rec) returning id into x;
    if i = 1 then s1 := x; else s2 := x; end if;
    foreach k in array array['master', 'performer', 'composition'] loop
      insert into public.ownership_splits (recording_id, composition_id, right_type, rights_holder_id, share_percent) values (case when k <> 'composition' then rec end, case when k = 'composition' then comp end, k, h, 100) returning id into x;
      insert into public.rights_evidence (ownership_split_id, kind, summary, source_url) values (x, 'other', 'Evidence for test', 'https://example.test');
      update public.ownership_splits set status = 'verified', verified_by = adm where id = x;
      insert into public.track_rights (agreement_id, recording_id, composition_id, right_type, streaming, reproduction, offline_download, status, verified_by) values (ag, case when k <> 'composition' then rec end, case when k = 'composition' then comp end, k, true, true, i = 1, 'verified', adm);
    end loop;
  end loop;
  update public.songs set status = 'published', published_at = now() where id in (s1, s2);

  -- opening a case
  n := pg_temp.file(s1); select id into c1 from public.copyright_claims where number = n;
  if n > 0 and pg_temp.st(s1) = 'published,APPROVED' then passes := passes + 1; else fails := fails || 'C01 a stranger''s complaint stopped a song; '; end if;
  if pg_temp.fails(format('select pg_temp.file(%L, ''{"honest":false}'', ''y'', repeat(''b'', 64))', s1), 'honest') and pg_temp.fails(format('select pg_temp.file(%L, ''{"text":"mine"}'', ''y'', repeat(''b'', 64))', s1), 'text')
    and pg_temp.fails(format('select pg_temp.file(%L, ''{"email":"nope"}'', ''y'', repeat(''b'', 64))', s1), 'email') and pg_temp.fails('select pg_temp.file(gen_random_uuid(), ''{}'', ''y'', repeat(''b'', 64))', 'song') then passes := passes + 1; else fails := fails || 'C02; '; end if;
  for i in 1..5 loop perform pg_temp.file(s2, '{}', 'spam', md5(i::text) || md5('z' || i)); end loop;
  if pg_temp.fails(format('select pg_temp.file(%L, ''{}'', ''spam'', repeat(''c'', 64))', s2), 'busy') then passes := passes + 1; else fails := fails || 'C03 flood; '; end if;
  if (select max(number) - min(number) + 1 = count(*) from public.copyright_claims) then passes := passes + 1; else fails := fails || 'C04 case numbers; '; end if;
  r := public.claim_case(code);
  if (r->>'number')::int = n and r->'song'->>'artist' = 'Case One' and r->>'paused' = 'false' and public.claim_case(repeat('d', 64)) is null then passes := passes + 1; else fails := fails || 'C05 ' || r::text; end if;

  -- the admin looks into it
  perform set_config('request.jwt.claims', json_build_object('sub', adm, 'role', 'authenticated')::text, true); set local role authenticated;
  if (select x2->>'waiting' from jsonb_array_elements(public.admin_claims()) x2 where x2->>'id' = c1::text) = 'true' and public.admin_claim(c1)->>'email' = 'mary@test.invalid' then passes := passes + 1; else fails := fails || 'C06; '; end if;
  perform public.admin_settle_claim(c1, 'pause', 'We are checking who owns this');
  if pg_temp.st(s1) = 'published,DISPUTED' and pg_temp.st(s2) = 'published,APPROVED' then passes := passes + 1; else fails := fails || 'C07 ' || pg_temp.st(s1) || '; '; end if;
  perform public.admin_claim_say(c1, 'barak', 'Looks doubtful to me'); perform public.admin_claim_say(c1, 'claimant', 'Please send the studio invoice', current_date + 10); perform public.admin_claim_say(c1, 'artist', 'Who paid for this recording?', current_date + 10);
  if pg_temp.fails(format('select public.admin_claim_say(%L, ''artist'', ''Reply please'', current_date - 3)', c1), 'date') then passes := passes + 1; else fails := fails || 'C08; '; end if;
  reset role; perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
  r := public.claim_case(code);
  if r::text like '%studio invoice%' and r::text not like '%doubtful%' and r::text not like '%Who paid%' and r->>'reply_by' is not null then passes := passes + 1; else fails := fails || 'C09 claimant sees private notes; '; end if;
  perform public.claim_say(code, 'Here is the invoice number: 77', false);

  -- the artist answers
  perform set_config('request.jwt.claims', json_build_object('sub', u1, 'role', 'authenticated')::text, true); set local role authenticated;
  r := public.portal_claims();
  if jsonb_array_length(r) = 1 and r->0->>'side' = 'artist' and r::text like '%Who paid%' and r::text not like '%invoice%' and r::text not like '%doubtful%' and r::text not ilike '%mary@%' then passes := passes + 1; else fails := fails || 'C10 ' || r::text; end if;
  if pg_temp.fails(format('select public.portal_claim_say(%L, ''This is my own recording from 2018, I have the files'', true, ''A One'', false)', c1), 'honest') and pg_temp.fails(format('select public.portal_claim_say(%L, ''mine'', true, ''A One'', true)', c1), 'text') then passes := passes + 1; else fails := fails || 'C11; '; end if;
  reset role; perform set_config('request.jwt.claims', json_build_object('sub', u2, 'role', 'authenticated')::text, true); set local role authenticated;
  if pg_temp.fails(format('select public.portal_claim_say(%L, ''Let me in'')', c1), 'not found') and pg_temp.fails(format('select public.admin_claim(%L)', c1), 'rights admins') and pg_temp.fails('select public.admin_history()', 'rights admins') and pg_temp.fails('select public.admin_reports(2026)', 'rights admins')
    and pg_temp.fails(format('select public.claim_say(%L, ''hi'', false)', code), 'permission') and (select count(*) from public.claim_contacts) = 0 and (select count(*) from public.claim_events) = 0 then passes := passes + 1; else fails := fails || 'C12 outsider; '; end if;

  -- upheld: down everywhere, contested, and back only by decision
  reset role; perform set_config('request.jwt.claims', json_build_object('sub', adm, 'role', 'authenticated')::text, true); set local role authenticated;
  perform public.admin_settle_claim(c1, 'uphold', 'The invoice names Mary Moyo');
  if pg_temp.st(s1) = 'taken_down,DISPUTED' and pg_temp.fails(format('select public.admin_publish_song(%L)', s1), '') and pg_temp.fails(format('select public.admin_settle_claim(%L, ''dismiss'', ''changed my mind'')', c1), 'closed') then passes := passes + 1; else fails := fails || 'C13 ' || pg_temp.st(s1) || '; '; end if;
  reset role; perform set_config('request.jwt.claims', json_build_object('sub', u1, 'role', 'authenticated')::text, true); set local role authenticated;
  perform public.portal_claim_say(c1, 'This is my own recording from 2018, I have the files and the contract.', true, 'A One', true);
  reset role;
  if (select status || blocking from public.copyright_claims where id = c1) = 'counter_noticetrue' and pg_temp.st(s1) = 'taken_down,DISPUTED' and public.claim_case(code)::text like '%A One%' then passes := passes + 1; else fails := fails || 'C14; '; end if;
  perform set_config('request.jwt.claims', json_build_object('sub', adm, 'role', 'authenticated')::text, true); set local role authenticated;
  perform public.admin_settle_claim(c1, 'reinstate', 'The contract shows the artist owns it');
  if pg_temp.st(s1) = 'published,APPROVED' then passes := passes + 1; else fails := fails || 'C15 ' || pg_temp.st(s1) || '; '; end if;
  reset role;
  if (select string_agg(action, ',' order by action) from public.takedown_actions where song_id = s1) = 'reinstate,takedown' and pg_temp.fails(format('select public.claim_say(%L, ''again'', false)', code), 'closed') then passes := passes + 1; else fails := fails || 'C16; '; end if;
  if pg_temp.fails('update public.claim_events set body = ''x''', '') and pg_temp.fails('delete from public.claim_events', '') and (select count(*) from public.claim_events where claim_id = c1) = 9 then passes := passes + 1; else fails := fails || 'C17 ' || (select count(*) from public.claim_events where claim_id = c1) || '; '; end if;
  -- the person withdraws
  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
  perform public.claim_say((select code_hash from public.claim_contacts where sender_hash = 'spam' limit 1), 'Sorry, wrong song', true);
  if (select count(*) from public.copyright_claims where status = 'withdrawn') = 1 then passes := passes + 1; else fails := fails || 'C18; '; end if;

  -- an artist's own report, and a case Barak opens itself
  perform set_config('request.jwt.claims', json_build_object('sub', u2, 'role', 'authenticated')::text, true); set local role authenticated;
  perform public.portal_report(s1, 'sample_clearance', 'They used a piece of my song in the bridge');
  if (select x2->>'side' from jsonb_array_elements(public.portal_claims()) x2 where x2->>'type' = 'sample_clearance') = 'claimant' then passes := passes + 1; else fails := fails || 'C19; '; end if;
  reset role; perform set_config('request.jwt.claims', json_build_object('sub', adm, 'role', 'authenticated')::text, true); set local role authenticated;
  c2 := public.admin_claim_open(jsonb_build_object('song', s2, 'type', 'takedown_request', 'name', 'A lawyer', 'text', 'Letter received by post on Monday', 'pause', true));
  if pg_temp.st(s2) = 'published,DISPUTED' and jsonb_array_length(public.admin_claim(c2)->'events') = 2 then passes := passes + 1; else fails := fails || 'C20; '; end if;
  -- rights that ended meanwhile keep a song down
  perform public.admin_settle_claim(c2, 'uphold', 'Agreed with the lawyer');
  if pg_temp.fails(format('select public.admin_end_agreement(%L, current_date - 1, ''The label asked'')', ag), 'date') and pg_temp.fails(format('select public.admin_end_agreement(%L, current_date, '''')', ag), 'say why') then passes := passes + 1; else fails := fails || 'C21; '; end if;
  r := public.admin_reports(extract(year from now())::int);
  if (r->'songs' @> '{"live":1,"taken_down":1,"cleared":1,"disputed":0}') and r->'places' @> '[{"country":"MZ","songs":1,"offline":1},{"country":"ZW","songs":1}]' and r->'cases'->>'open' = '5' and r->'cases'->>'opened' = '8' and r->'agreements'->0->>'songs' = '1' then passes := passes + 1; else fails := fails || 'C22 ' || (r - 'funds')::text; end if;
  if public.admin_end_agreement(ag, (now() at time zone 'UTC')::date, 'The label asked us to stop') = 1 and pg_temp.st(s1) like 'taken_down,%' then passes := passes + 1; else fails := fails || 'C23 ' || pg_temp.st(s1) || '; '; end if;
  perform public.admin_settle_claim(c2, 'reinstate', 'The lawyer took it back');
  if pg_temp.st(s2) like 'taken_down,%' then passes := passes + 1; else fails := fails || 'C24 came back without rights; '; end if;

  -- history
  r := public.admin_history('cases', 'lawyer');
  if jsonb_array_length(r) >= 3 and r->0->>'who' = 'adm5' and r->0->'changes'->'status'->>1 = 'dismissed' then passes := passes + 1; else fails := fails || 'C25 ' || coalesce((r->0)::text, 'none'); end if;
  if jsonb_array_length(public.admin_history('rights', 'CASE-1')) >= 2 and jsonb_array_length(public.admin_history()) = 50 and (public.admin_history('all', null, (public.admin_history()->49->>'id')::bigint)->0->>'id')::bigint < (public.admin_history()->49->>'id')::bigint
    and public.admin_history('all', 'mary@test') = '[]' then passes := passes + 1; else fails := fails || 'C26; '; end if;
  reset role;
  if pg_temp.fails('delete from public.admin_audit_log', '') and pg_temp.fails('update public.admin_audit_log set action = ''x''', '') then passes := passes + 1; else fails := fails || 'C27 history edited; '; end if;
  raise exception 'RESULT: % passed; FAILURES: %', passes, coalesce(nullif(fails, ''), 'none');
end
$$;
rollback;
