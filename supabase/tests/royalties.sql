-- BARAK · Rights Phase 6 · Royalty tests, against figures worked out by hand. Always rolls back.
begin;
create function pg_temp.holder(n text, k text default 'label') returns uuid language sql as $$ insert into public.rights_holders (kind, legal_name) values (k, n) returning id $$;
create function pg_temp.agr(ref text, h uuid, model text, d1 date, d2 date default null, ww boolean default true) returns uuid language plpgsql as $$
declare x uuid; begin
  insert into public.licence_agreements (reference, licensor_id, agreement_type, financial_model, worldwide, starts_on, ends_on) values (ref, h, 'label', model, ww, d1, d2) returning id into x;
  if not ww then insert into public.licence_territories (agreement_id, country_code) values (x, 'MZ'); end if;
  insert into public.rights_evidence (agreement_id, kind, summary, source_url) values (x, 'signed_agreement', 'Signed agreement', 'https://example.test');
  update public.licence_agreements set status = 'verified', verified_by = '44444444-4444-4444-4444-444444444444' where id = x; return x; end $$;
create function pg_temp.tr(ag uuid, rec uuid, comp uuid, k text) returns uuid language plpgsql as $$
declare x uuid; begin
  if not exists (select 1 from public.ownership_splits where right_type = k and (recording_id = rec or composition_id = comp)) then
    insert into public.ownership_splits (recording_id, composition_id, right_type, rights_holder_id, share_percent) select rec, comp, k, licensor_id, 100 from public.licence_agreements where id = ag returning id into x;
    insert into public.rights_evidence (ownership_split_id, kind, summary, source_url) values (x, 'other', 'Evidence for test', 'https://example.test');
    update public.ownership_splits set status = 'verified', verified_by = '44444444-4444-4444-4444-444444444444' where id = x;
  end if;
  insert into public.track_rights (agreement_id, recording_id, composition_id, right_type, streaming, reproduction, offline_download, status, verified_by) values (ag, rec, comp, k, true, true, true, 'verified', '44444444-4444-4444-4444-444444444444') returning id into x; return x; end $$;
create function pg_temp.play(s uuid, c text, at_ timestamptz, n int) returns void language sql as $$
  insert into public.stream_events (ticket, song_id, country_code, started_at, listened_ms, qualified, session_hash) select gen_random_uuid(), s, c, at_, 60000, true, repeat('a', 64) from generate_series(1, n) $$;
create function pg_temp.fails(q text, why text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then return sqlerrm like '%' || why || '%'; end $$;
create function pg_temp.bal(h uuid) returns table (balance numeric, held numeric) language sql security definer as $$ select * from private.royalty_balance(h) $$;
grant execute on all functions in schema pg_temp to authenticated;
do $$
declare
  adm constant uuid := '44444444-4444-4444-4444-444444444444'; u1 constant uuid := '11111111-1111-1111-1111-111111111111'; u2 constant uuid := '22222222-2222-2222-2222-222222222222';
  art uuid; lab uuid; ha uuid; hb uuid; hs uuid; hf uuid; hr uuid; hg uuid; a1 uuid; a2 uuid; a3 uuid; a4 uuid; a5 uuid; a6 uuid; s1 uuid; s2 uuid; r1 uuid; r2 uuid; c1 uuid; c2 uuid; x uuid; r jsonb; n int; v numeric; w numeric; t uuid; passes int := 0; fails text := ''; got text; b record;
begin
  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
  insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, created_at, updated_at)
    select u, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', e || '@test.invalid', '{}', now(), now() from (values (adm, 'adm7'), (u1, 'a17'), (u2, 'a27')) v(u, e);
  insert into public.user_roles (user_id, role) values (adm, 'admin'), (u1, 'artist'), (u2, 'artist');
  insert into public.artists (slug, stage_name, status, verified_at, owner_profile_id) values ('roy-a', 'Roy', 'verified', now(), u1) returning id into art;
  insert into public.labels (name, owner_profile_id) values ('Roy Label', u2) returning id into lab;
  ha := pg_temp.holder('Artist A', 'person'); update public.rights_holders set artist_id = art where id = ha; hb := pg_temp.holder('Label B'); update public.rights_holders set label_id = lab where id = hb;
  hs := pg_temp.holder('Society S', 'collective_society'); hf := pg_temp.holder('Fixed F'); hr := pg_temp.holder('Share R'); hg := pg_temp.holder('Guarantee G');
  insert into public.recordings (title) values ('R1') returning id into r1; insert into public.recordings (title) values ('R2') returning id into r2;
  insert into public.compositions (title) values ('C1') returning id into c1; insert into public.compositions (title) values ('C2') returning id into c2;
  insert into public.recording_compositions values (r1, c1, 1), (r2, c2, 1);
  insert into public.songs (primary_artist_id, title, duration_ms, recording_id) values (art, 'S1', 180000, r1) returning id into s1;
  insert into public.songs (primary_artist_id, title, duration_ms, recording_id) values (art, 'S2', 180000, r2) returning id into s2;
  a1 := pg_temp.agr('ROY-1', ha, 'revenue_pool', '2026-01-01'); a2 := pg_temp.agr('ROY-2', hb, 'revenue_pool', '2026-01-01', null, false); a3 := pg_temp.agr('ROY-3', hs, 'per_usage', '2026-01-01');
  a4 := pg_temp.agr('ROY-4', hf, 'fixed_annual_fee', '2026-01-15', '2027-01-14'); a5 := pg_temp.agr('ROY-5', hr, 'revenue_share', '2026-01-01', '2026-01-31'); a6 := pg_temp.agr('ROY-6', hg, 'minimum_guarantee', '2025-02-01', '2026-01-31');
  t := pg_temp.tr(a1, r1, null, 'master'); perform pg_temp.tr(a1, r1, null, 'performer'); perform pg_temp.tr(a1, null, c1, 'composition');
  perform pg_temp.tr(a2, r2, null, 'master'); perform pg_temp.tr(a3, null, c2, 'composition');
  perform pg_temp.play(s1, 'MZ', '2026-01-10', 3); perform pg_temp.play(s2, 'MZ', '2026-01-10', 5); perform pg_temp.play(s2, 'US', '2026-01-10', 1);
  insert into public.offline_plays (id, song_id, country_code, started_at, listened_ms, valid) values (gen_random_uuid(), s1, 'MZ', '2026-01-12', 60000, true), (gen_random_uuid(), s1, 'MZ', '2026-01-12', 60000, false);
  insert into public.stream_events (ticket, song_id, country_code, started_at, listened_ms, qualified, reason, session_hash) values (gen_random_uuid(), s1, 'MZ', '2026-01-10', 9000, false, 'too short', repeat('b', 64));

  perform set_config('request.jwt.claims', json_build_object('sub', adm, 'role', 'authenticated')::text, true); set local role authenticated;
  perform public.admin_fund_add('donation', '{"day":"2026-01-02","type":"foundation","who":"Test Trust","currency":"USD","amount":20000,"restriction":"music_rights","method":"Bank","reference":"R-1"}');
  perform public.admin_fund_add('reserve', jsonb_build_object('day', '2026-01-02', 'currency', 'USD', 'amount', 600, 'agreement', a6, 'note', 'Guarantee for ROY-6'));
  -- nothing can be closed until every contract has its terms, money and payee
  r := public.admin_royalty_month('2026-01-01');
  if (select count(*) from jsonb_array_elements(r->'problems') p where p->>'code' = 'terms') = 6 and r->>'plays' = '10' and r->'refused'->>'too short' = '1' then passes := passes + 1; else fails := fails || 'Y01 ' || r::text; end if;
  if pg_temp.fails('select public.admin_royalty_close(''2026-01-01'')', 'not ready') then passes := passes + 1; else fails := fails || 'Y02; '; end if;
  if pg_temp.fails(format('select public.admin_royalty_terms(%L, ''{"currency":"USD","source":"Clause 4"}'')', a1), 'incomplete') then passes := passes + 1; else fails := fails || 'Y03 terms with no figures; '; end if;
  if pg_temp.fails(format('select public.admin_royalty_terms(%L, ''{"currency":"USD","source":"Clause 4","master":60,"performer":60}'')', a1), 'incomplete') then passes := passes + 1; else fails := fails || 'Y04 over 100; '; end if;
  if pg_temp.fails(format('select public.admin_royalty_terms(%L, ''{"currency":"USD","source":"Clause 4","master":60,"annual":600}'')', a6), 'guarantee') then passes := passes + 1; else fails := fails || 'Y05 unfunded guarantee; '; end if;
  if pg_temp.fails(format('select public.admin_royalty_terms(%L, ''{"currency":"USD","master":60}'')', a1), 'source') then passes := passes + 1; else fails := fails || 'Y06 no source; '; end if;
  perform public.admin_royalty_terms(a1, '{"currency":"USD","source":"Clause 4","master":40,"performer":10,"composition":20,"deductions":[{"label":"Admin fee","percent":10}]}');
  perform public.admin_royalty_terms(a2, '{"currency":"USD","source":"Clause 4","master":50}');
  perform public.admin_royalty_terms(a3, '{"currency":"USD","source":"Tariff 2","per_play":0.01}');
  perform public.admin_royalty_terms(a4, '{"currency":"USD","source":"Clause 2","annual":1200}');
  perform public.admin_royalty_terms(a5, '{"currency":"USD","source":"Clause 2","income":20}');
  perform public.admin_royalty_terms(a6, '{"currency":"USD","source":"Clause 2","master":10,"annual":600,"guarantee_funding":"Grant 7, set aside"}');
  perform public.admin_royalty_payee(ha, '{"currency":"USD","min_payout":25,"withholding":10,"withholding_note":"Tax rule for non-residents"}'); perform public.admin_royalty_payee(hb, '{"currency":"MZN"}');
  foreach x in array array[hs, hf, hr, hg] loop perform public.admin_royalty_payee(x, '{"currency":"USD"}'); end loop;
  if (select string_agg(p->>'code', ',' order by p->>'code') from jsonb_array_elements(public.admin_royalty_month('2026-01-01')->'problems') p) = 'income,pool' then passes := passes + 1; else fails := fails || 'Y07 ' || (public.admin_royalty_month('2026-01-01')->'problems')::text; end if;
  if pg_temp.fails('select public.admin_royalty_input(''pool'', ''{"month":"2026-01","currency":"USD","amount":1000,"source":""}'')', 'funding') then passes := passes + 1; else fails := fails || 'Y08 pool without funding; '; end if;
  perform public.admin_royalty_input('pool', '{"month":"2026-01","currency":"USD","amount":1000,"source":"Donations, January"}');
  perform public.admin_royalty_input('income', jsonb_build_object('month', '2026-01', 'agreement', a5, 'amount', 500, 'source', 'Sponsorship named in clause 2'));
  if (public.admin_royalty_month('2026-01-01')->'problems') = '[{"code":"rate","what":"USD → MZN"}]' then passes := passes + 1; else fails := fails || 'Y09 ' || (public.admin_royalty_month('2026-01-01')->'problems')::text; end if;
  perform public.admin_royalty_input('rate', '{"from":"USD","to":"MZN","day":"2026-01-30","rate":64,"source":"Bank of Mozambique"}');
  r := public.admin_royalty_month('2026-01-01'); n := public.admin_royalty_close('2026-01-01');
  if r->'problems' = '[]' and jsonb_array_length(r->'lines') = n and n = 9 then passes := passes + 1; else fails := fails || 'Y10 lines ' || n || ' ' || (r->'lines')::text; end if;

  -- 9 pool plays: A had 4 (one offline), B 5. The American play of S2 is outside B's territory and pays only the composer's society.
  select string_agg(h.legal_name || ' ' || z.t, '; ' order by h.legal_name) into got from (select rights_holder_id, trim_scale(sum(amount))::text t from public.royalty_line_items group by 1) z join public.rights_holders h on h.id = z.rights_holder_id;
  if got = 'Artist A 279.999998; Fixed F 100; Guarantee G 600; Label B 17777.777728; Share R 100; Society S 0.06' then passes := passes + 1; else fails := fails || 'Y11 ' || got || '; '; end if;
  if (select sum(source_amount) from public.royalty_line_items where kind = 'pool') <= 1000 then passes := passes + 1; else fails := fails || 'Y12 more than the pool; '; end if;
  if pg_temp.fails('select public.admin_royalty_close(''2026-01-01'')', 'not ready') then passes := passes + 1; else fails := fails || 'Y13 closed twice; '; end if;
  if pg_temp.fails('select public.admin_royalty_input(''pool'', ''{"month":"2026-01","currency":"USD","amount":9,"source":"later change"}'')', 'closed') and pg_temp.fails(format('select public.admin_royalty_terms(%L, ''{"from":"2026-01","currency":"USD","source":"Clause 4","master":90}'')', a1), 'closed') then passes := passes + 1; else fails := fails || 'Y14 closed month changed; '; end if;
  reset role;
  if pg_temp.fails('update public.royalty_line_items set amount = 1', 'cannot be changed') and pg_temp.fails('delete from public.royalty_line_items', 'cannot be changed') and pg_temp.fails('delete from public.royalty_months', 'cannot be changed') then passes := passes + 1; else fails := fails || 'Y15 books edited; '; end if;
  -- a phone reports a January play after January closed: it counts once, in February
  insert into public.offline_plays (id, song_id, country_code, started_at, listened_ms, valid) values (gen_random_uuid(), s1, 'MZ', '2026-01-20', 60000, true);
  set local role authenticated;
  if (public.admin_royalty_month('2026-02-01')->>'plays') = '1' and pg_temp.fails('select public.admin_royalty_close(''2026-03-01'')', 'not ready') then passes := passes + 1; else fails := fails || 'Y16 late play; '; end if;
  perform public.admin_royalty_input('pool', '{"month":"2026-02","currency":"USD","amount":100,"source":"Donations, February"}');
  perform public.admin_royalty_close('2026-02-01');
  -- all of the pool's plays are A's: 100 x 70% less 10% = 63
  if (select sum(amount) from public.royalty_line_items where rights_holder_id = ha and month = '2026-02-01') = 63 and (select count(*) from public.royalty_line_items where month = '2026-02-01') = 5 then passes := passes + 1; else fails := fails || 'Y17 February; '; end if;

  -- payments
  select * into b from pg_temp.bal(ha);
  if b.balance = 342.999998 and b.held = 0 then passes := passes + 1; else fails := fails || 'Y18 ' || b::text; end if;
  if pg_temp.fails(format('select public.admin_royalty_pay(%L, ''{"amount":343,"paid_on":"2026-03-05","method":"M-Pesa","reference":"T1"}'')', ha), 'more than is owed') then passes := passes + 1; else fails := fails || 'Y19 overpaid; '; end if;
  if pg_temp.fails(format('select public.admin_royalty_pay(%L, ''{"amount":10,"paid_on":"2026-03-05","method":"M-Pesa","reference":"T1"}'')', ha), 'minimum') then passes := passes + 1; else fails := fails || 'Y20 minimum; '; end if;
  perform public.admin_royalty_pay(ha, '{"amount":200,"paid_on":"2026-03-05","method":"M-Pesa","reference":"T1"}');
  if (select withheld || ',' || net from public.royalty_payments where reference = 'T1') = '20.00,180.00' and pg_temp.fails(format('select public.admin_royalty_pay(%L, ''{"amount":50,"paid_on":"2026-03-05","method":"M-Pesa","reference":"t1"}'')', ha), 'duplicate') then passes := passes + 1; else fails := fails || 'Y21 same payment twice; '; end if;
  -- a dispute holds the money until it is settled
  reset role; insert into public.copyright_claims (recording_id, claim_type, claimant_name, description) select recording_id, 'ownership_dispute', 'X', 'Disputed in a test' from public.songs where id = s1 returning id into x; set local role authenticated;
  if pg_temp.fails(format('select public.admin_royalty_pay(%L, ''{"amount":50,"paid_on":"2026-03-05","method":"M-Pesa","reference":"T2"}'')', ha), 'more than is owed') then passes := passes + 1; else fails := fails || 'Y22 paid while disputed; '; end if;
  reset role; update public.copyright_claims set status = 'dismissed', resolution = 'none', resolved_by = adm, resolved_at = now() where id = x; set local role authenticated;

  -- statements
  if pg_temp.fails('select public.admin_royalty_statements(''2026-01-01'')', 'close every month') then passes := passes + 1; else fails := fails || 'Y23; '; end if;
  perform public.admin_royalty_close('2026-03-01'); n := public.admin_royalty_statements('2026-01-01');
  if n = 6 and (select earned || ',' || deducted || ',' || paid || ',' || closing from public.royalty_statements where rights_holder_id = ha) = '381.111109,-38.111111,200.000000,142.999998' then passes := passes + 1; else fails := fails || 'Y24 ' || n || ' ' || (select earned || ',' || deducted || ',' || paid || ',' || closing from public.royalty_statements where rights_holder_id = ha); end if;
  if (select closing from public.royalty_statements where rights_holder_id = hf) = 300 and public.admin_royalty_statements('2026-01-01') = 0 then passes := passes + 1; else fails := fails || 'Y25 twice; '; end if;
  if pg_temp.fails(format('select public.admin_royalty_pay(%L, ''{"amount":50,"paid_on":"2026-03-20","method":"M-Pesa","reference":"T3"}'')', ha), 'date') then passes := passes + 1; else fails := fails || 'Y26 dated into an issued statement; '; end if;
  if pg_temp.fails(format('select public.admin_royalty_correct(%L, 5, ''no'')', ha), 'say why') then passes := passes + 1; else fails := fails || 'Y27; '; end if;
  perform public.admin_royalty_correct(ha, -12.5, 'Counted twice by the society');
  perform public.admin_royalty_unpay((select id from public.royalty_payments where reference = 'T1'), 'Transfer bounced');
  select * into b from pg_temp.bal(ha);
  if b.balance = 330.499998 and pg_temp.fails(format('select public.admin_royalty_unpay(%L, ''Transfer bounced'')', (select id from public.royalty_payments where reference = 'T1' and gross > 0)), 'duplicate') then passes := passes + 1; else fails := fails || 'Y28 ' || b::text; end if;
  -- the guarantee was paid once; the ended contracts stop; the yearly fee pays exactly twelve months
  for n in 4..12 loop perform public.admin_royalty_input('pool', jsonb_build_object('month', '2026-' || lpad(n::text, 2, '0'), 'currency', 'USD', 'amount', 0, 'source', 'nothing funded')); end loop;
  reset role;
  select count(*) into n from generate_series('2025-12-01'::date, '2027-04-01', interval '1 month') m cross join lateral private.royalty_lines(m::date) q where q.kind = 'annual_fee';
  if n = 12 and (select count(*) from public.royalty_line_items where kind = 'guarantee') = 1 and (select count(*) from public.royalty_line_items where kind = 'income_share') = 1 then passes := passes + 1; else fails := fails || 'Y29 ' || n || '; '; end if;

  -- who sees what
  perform set_config('request.jwt.claims', json_build_object('sub', u1, 'role', 'authenticated')::text, true); set local role authenticated;
  r := public.portal_royalties();
  if jsonb_array_length(r->'statements') = 1 and jsonb_array_length(r->'payments') = 2 and r->'accounts'->0->>'name' = 'Artist A' and (r->'plays'->0->>'online')::int + (r->'plays'->1->>'online')::int = 9 then passes := passes + 1; else fails := fails || 'Y30 ' || r::text; end if;
  r := public.royalty_statement((r->'statements'->0->>'id')::uuid);
  if jsonb_array_length(r->'lines') = 8 and r->>'number' = 'BRK-2026Q1-' || right(r->>'number', 4) then passes := passes + 1; else fails := fails || 'Y31 ' || r::text; end if;
  select count(*) into n from public.royalty_line_items; if n = 0 then passes := passes + 1; else fails := fails || 'Y32; '; end if;
  if pg_temp.fails('select public.admin_royalties()', 'rights admins') and pg_temp.fails('select public.admin_royalty_close(''2026-04-01'')', 'rights admins') and pg_temp.fails(format('select public.admin_royalty_pay(%L, ''{}'')', ha), 'rights admins') then passes := passes + 1; else fails := fails || 'Y33; '; end if;
  if pg_temp.fails(format('select public.record_stream(gen_random_uuid(), %L, ''MZ'', now(), 60000, repeat(''a'', 64))', s1), 'permission') then passes := passes + 1; else fails := fails || 'Y34 listener writes plays; '; end if;
  reset role; select id into x from public.royalty_statements where rights_holder_id = ha;
  perform set_config('request.jwt.claims', json_build_object('sub', u2, 'role', 'authenticated')::text, true); set local role authenticated;
  if pg_temp.fails(format('select public.royalty_statement(%L)', x), 'not found') and public.portal_royalties()->'accounts'->0->>'name' = 'Label B' then passes := passes + 1; else fails := fails || 'Y35 another person''s statement; '; end if;
  reset role;

  -- online plays: one ticket, one play, and only if the time really passed
  x := gen_random_uuid();
  if public.record_stream(x, s1, 'MZ', now() - interval '3 minutes', 170000, repeat('c', 64)) and not public.record_stream(x, s1, 'MZ', now() - interval '3 minutes', 170000, repeat('c', 64)) then passes := passes + 1; else fails := fails || 'Y36; '; end if;
  if not public.record_stream(gen_random_uuid(), s1, 'MZ', now() - interval '1 minute', 170000, repeat('c', 64)) and not public.record_stream(gen_random_uuid(), s1, 'MZ', now() - interval '20 minutes', 900000, repeat('c', 64)) and not public.record_stream(gen_random_uuid(), s1, 'ZZ', now() - interval '3 minutes', 170000, repeat('c', 64)) and not public.record_stream(gen_random_uuid(), s1, 'MZ', now() - interval '3 minutes', 20000, repeat('c', 64)) then passes := passes + 1; else fails := fails || 'Y37; '; end if;
  for n in 1..25 loop perform public.record_stream(gen_random_uuid(), s2, 'MZ', now() - interval '3 minutes', 100000, repeat('d', 64)); end loop;
  if (select count(*) from public.stream_events where session_hash = repeat('d', 64) and qualified) = 20 then passes := passes + 1; else fails := fails || 'Y38 repeats; '; end if;
  -- the same right promised twice stops the month
  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
  a2 := pg_temp.agr('ROY-9', hg, 'per_usage', '2026-01-01'); perform pg_temp.tr(a2, (select recording_id from public.songs where id = s1), null, 'master');
  insert into public.royalty_terms (agreement_id, starts_month, currency, per_play, source, created_by) values (a2, '2026-01-01', 'USD', 1, 'Clause 1', adm);
  if private.royalty_problems(date_trunc('month', now())::date) @> '[{"code":"double","what":"R1"}]' then passes := passes + 1; else fails := fails || 'Y39 promised twice; '; end if;
  raise exception 'RESULT: % passed; FAILURES: %', passes, coalesce(nullif(fails, ''), 'none');
end
$$;
rollback;
