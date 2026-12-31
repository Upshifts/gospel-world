-- BARAK · Rights Phase 7 · Donations and Music Rights Fund tests. Always rolls back.
begin;
create function pg_temp.fails(q text, why text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then return sqlerrm like '%' || why || '%'; end $$;
create function pg_temp.add(k text, p jsonb) returns uuid language sql as $$ select public.admin_fund_add(k, '{"day":"2026-03-01","currency":"USD","method":"Bank","note":"Agreed at the meeting"}'::jsonb || p) $$;
create function pg_temp.no(k text, p jsonb, why text) returns boolean language sql as $$ select pg_temp.fails(format('select pg_temp.add(%L, %L)', k, p), why) $$;
create function pg_temp.pot(c text default 'USD') returns text language sql security definer as $$ select concat_ws('/', trim_scale(general), trim_scale(purpose), trim_scale(rights), trim_scale(owed), trim_scale(set_aside), trim_scale(reserved), trim_scale(free)) from private.fund_pots() where currency = c $$;
create function pg_temp.probs(m date) returns text language sql security definer as $$ select string_agg(x->>'code' || coalesce(' ' || trim_scale((x->>'short')::numeric), ''), ',' order by x->>'code') from jsonb_array_elements(private.royalty_problems(m)) x $$;
grant execute on all functions in schema pg_temp to authenticated;
do $$
declare adm constant uuid := '44444444-4444-4444-4444-444444444444'; u1 constant uuid := '11111111-1111-1111-1111-111111111111';
  passes int := 0; fails text := ''; g1 uuid; g2 uuid; x uuid; h uuid; f uuid; gu uuid; n int; r jsonb;
begin
  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
  insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, created_at, updated_at)
    select u, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', e || '@test.invalid', '{}', now(), now() from (values (adm, 'adm6'), (u1, 'a16')) v(u, e);
  insert into public.user_roles (user_id, role) values (adm, 'admin'), (u1, 'artist');
  insert into public.rights_holders (kind, legal_name) values ('label', 'Fund Label') returning id into h;
  foreach x in array array[gen_random_uuid(), gen_random_uuid()] loop
    insert into public.licence_agreements (id, reference, licensor_id, agreement_type, financial_model, worldwide, starts_on)
      values (x, 'FUN-' || left(x::text, 4), h, 'label', case when f is null then 'fixed_annual_fee' else 'minimum_guarantee' end, true, case when f is null then '2026-01-01'::date else '2026-02-01' end);
    insert into public.rights_evidence (agreement_id, kind, summary, source_url) values (x, 'signed_agreement', 'Signed agreement', 'https://example.test');
    update public.licence_agreements set status = 'verified', verified_by = adm where id = x;
    if f is null then f := x; else gu := x; end if;
  end loop;
  perform set_config('request.jwt.claims', json_build_object('sub', adm, 'role', 'authenticated')::text, true); set local role authenticated;

  g1 := pg_temp.add('donation', '{"type":"individual","amount":100,"fee":2.5,"restriction":"none","reference":"A1"}');
  perform pg_temp.add('donation', '{"type":"church","who":"Grace Church","amount":400,"restriction":"none","reference":"A2"}');
  g2 := pg_temp.add('donation', '{"type":"foundation","who":"Mercy Trust","amount":300,"restriction":"purpose","purpose":"Recording equipment","reference":"A3"}');
  perform pg_temp.add('donation', '{"type":"ministry","who":"Zion","amount":200,"restriction":"music_rights","reference":"A4"}');
  if pg_temp.pot() = '497.5/300/200/0/0/0/200' then passes := passes + 1; else fails := fails || 'F01 ' || pg_temp.pot() || '; '; end if;
  if pg_temp.no('donation', '{"type":"individual","amount":100,"restriction":"none","reference":"a1"}', 'duplicate') then passes := passes + 1; else fails := fails || 'F02 same gift twice; '; end if;
  if pg_temp.no('donation', '{"type":"individual","amount":100,"restriction":"purpose","reference":"A9"}', 'donation_purpose') and pg_temp.no('donation', '{"type":"individual","amount":-5,"restriction":"none","reference":"A9"}', 'amount')
    and pg_temp.no('donation', '{"type":"individual","amount":5,"day":"2099-01-01","restriction":"none","reference":"A9"}', 'date') then passes := passes + 1; else fails := fails || 'F03; '; end if;

  -- a gift with a purpose is spent only on it, and never becomes general money
  if pg_temp.no('expense', '{"type":"hosting","who":"Host","amount":498,"reference":"E0"}', 'more than is there') then passes := passes + 1; else fails := fails || 'F04 spent a restricted gift; '; end if;
  perform pg_temp.add('expense', '{"type":"hosting","who":"Host","amount":97.5,"reference":"E1"}');
  perform pg_temp.add('expense', jsonb_build_object('type', 'equipment', 'who', 'Shop', 'amount', 250, 'reference', 'E2', 'donation', g2));
  if pg_temp.no('expense', jsonb_build_object('type', 'equipment', 'who', 'Shop', 'amount', 51, 'reference', 'E3', 'donation', g2), 'more than is there')
    and pg_temp.no('expense', jsonb_build_object('type', 'other', 'who', 'Shop', 'amount', 1, 'reference', 'E4', 'donation', g1), 'check the gift') then passes := passes + 1; else fails := fails || 'F05; '; end if;
  if pg_temp.pot() = '400/50/200/0/0/0/200' then passes := passes + 1; else fails := fails || 'F06 ' || pg_temp.pot() || '; '; end if;

  -- the yearly budget
  if pg_temp.no('allocate', '{"amount":100}', 'over the budget') then passes := passes + 1; else fails := fails || 'F07 no budget; '; end if;
  perform pg_temp.add('budget', '{"year":2026,"amount":350}');
  if pg_temp.no('allocate', '{"amount":351}', 'over the budget') and pg_temp.no('allocate', '{"amount":401}', 'more than is there') and pg_temp.no('allocate', '{"amount":100,"day":"2025-05-05"}', 'over the budget') then passes := passes + 1; else fails := fails || 'F08; '; end if;
  perform pg_temp.add('allocate', '{"amount":300}');
  if pg_temp.pot() = '100/50/500/0/0/0/500' and pg_temp.no('return', '{"amount":301}', 'more than is there') then passes := passes + 1; else fails := fails || 'F09 a gift for artists came back as general money ' || pg_temp.pot() || '; '; end if;
  perform pg_temp.add('return', '{"amount":50}');
  if pg_temp.pot() = '150/50/450/0/0/0/450' then passes := passes + 1; else fails := fails || 'F10; '; end if;

  -- royalties cannot go beyond the fund
  if pg_temp.fails('select public.admin_royalty_input(''pool'', ''{"month":"2026-01","currency":"USD","amount":451,"source":"Donations"}'')', 'not enough') then passes := passes + 1; else fails := fails || 'F11 pool beyond the fund; '; end if;
  perform public.admin_royalty_input('pool', '{"month":"2026-01","currency":"USD","amount":400,"source":"Donations"}');
  if pg_temp.pot() = '150/50/450/0/400/0/50' and pg_temp.no('return', '{"amount":60}', 'more than is there') then passes := passes + 1; else fails := fails || 'F12 ' || pg_temp.pot() || '; '; end if;
  if pg_temp.fails('select public.admin_royalty_input(''pool'', ''{"month":"2026-01","currency":"USD","amount":451,"source":"Donations"}'')', 'not enough')
    and pg_temp.fails('select public.admin_royalty_input(''pool'', ''{"month":"2026-02","currency":"USD","amount":51,"source":"Donations"}'')', 'not enough') then passes := passes + 1; else fails := fails || 'F13; '; end if;
  perform public.admin_royalty_input('pool', '{"month":"2026-01","currency":"USD","amount":0,"source":"Nothing set aside"}');
  perform public.admin_royalty_payee(h, '{"currency":"USD"}');
  perform public.admin_royalty_terms(f, '{"currency":"USD","source":"Clause 2","annual":6000}');
  if pg_temp.probs('2026-01-01') = 'funds 50' and pg_temp.fails('select public.admin_royalty_close(''2026-01-01'')', 'not ready') then passes := passes + 1; else fails := fails || 'F14 ' || coalesce(pg_temp.probs('2026-01-01'), 'none') || '; '; end if;
  perform pg_temp.add('donation', '{"type":"ministry","who":"Zion","amount":100,"restriction":"music_rights","reference":"A5"}');
  perform public.admin_royalty_close('2026-01-01');
  if pg_temp.pot() = '150/50/550/500/0/0/50' then passes := passes + 1; else fails := fails || 'F15 ' || pg_temp.pot() || '; '; end if;
  if pg_temp.fails(format('select public.admin_royalty_correct(%L, 51, ''Underpaid in January'')', h), 'not enough') then passes := passes + 1; else fails := fails || 'F16; '; end if;
  -- paying what is owed changes the debt, not the fund: it was counted when it was promised
  perform public.admin_royalty_pay(h, '{"amount":200,"paid_on":"2026-03-05","method":"Bank","reference":"P1"}');
  r := public.admin_funds(2026);
  if pg_temp.pot() = '150/50/550/500/0/0/50' and r->'royalties'->0 @> '{"unpaid":300,"paid":200}' then passes := passes + 1; else fails := fails || 'F17 ' || (r->'royalties')::text || '; '; end if;

  -- a guarantee needs its money put aside first
  perform public.admin_royalty_terms(gu, '{"currency":"USD","source":"Clause 3","annual":120,"master":50,"guarantee_funding":"Put aside in March"}');
  perform pg_temp.add('donation', '{"type":"foundation","who":"Big Trust","amount":1000,"restriction":"music_rights","reference":"A6"}');
  if pg_temp.probs('2026-02-01') = 'reserve' then passes := passes + 1; else fails := fails || 'F18 ' || coalesce(pg_temp.probs('2026-02-01'), 'none') || '; '; end if;
  if pg_temp.no('reserve', jsonb_build_object('amount', 5000, 'agreement', gu), 'more than is there') and pg_temp.no('reserve', jsonb_build_object('amount', 10, 'agreement', f), 'check the agreement') then passes := passes + 1; else fails := fails || 'F19; '; end if;
  perform pg_temp.add('reserve', jsonb_build_object('amount', 120, 'agreement', gu));
  if pg_temp.probs('2026-02-01') is null and pg_temp.pot() = '150/50/1550/500/0/120/930' and pg_temp.no('release', jsonb_build_object('amount', 121, 'agreement', gu), 'more than is there') then passes := passes + 1; else fails := fails || 'F20 ' || pg_temp.pot() || coalesce(pg_temp.probs('2026-02-01'), '') || '; '; end if;

  -- changing money
  perform pg_temp.add('exchange', '{"pot":"rights","amount":100,"to_currency":"MZN","to_amount":6400}');
  if pg_temp.pot() = '150/50/1450/500/0/120/830' and pg_temp.pot('MZN') = '0/0/6400/0/0/0/6400' and pg_temp.no('exchange', '{"pot":"general","amount":151,"to_currency":"MZN","to_amount":9}', 'more than is there') then passes := passes + 1; else fails := fails || 'F21; '; end if;

  -- written conditions win over what is typed
  x := pg_temp.add('agreement', '{"type":"grant","who":"Hope Foundation","reference":"HF-7","amount":5000,"restriction":"purpose","purpose":"Choir recordings"}');
  perform pg_temp.add('donation', jsonb_build_object('type', 'foundation', 'agreement', x, 'amount', 1000, 'restriction', 'none', 'reference', 'A7'));
  r := public.admin_funds(2026);
  if pg_temp.pot() = '150/1050/1450/500/0/120/830' and r->'agreements'->0 @> '{"promised":5000,"received":1000}' then passes := passes + 1; else fails := fails || 'F22 ' || pg_temp.pot() || '; '; end if;

  -- undoing leaves both records
  perform public.admin_fund_undo('donation', g1, 'The transfer bounced');
  if pg_temp.pot() like '52.5/%' and pg_temp.fails(format('select public.admin_fund_undo(''donation'', %L, ''The transfer bounced'')', g1), 'duplicate')
    and pg_temp.fails(format('select public.admin_fund_undo(''donation'', %L, ''The transfer bounced'')', g2), 'already spent') then passes := passes + 1; else fails := fails || 'F23 ' || pg_temp.pot() || '; '; end if;
  perform public.admin_fund_undo('expense', (select id from public.operating_expenses where reference = 'E1'), 'The payment failed');
  if pg_temp.pot() like '150/%' then passes := passes + 1; else fails := fails || 'F24; '; end if;
  select case when max(number) = count(*) then count(*) end into n from public.donations;
  reset role;
  if n = 8 and (select count(*) from public.admin_audit_log where action like 'fund.%' and actor_id = adm) >= 15 then passes := passes + 1; else fails := fails || 'F25 ' || n || '; '; end if;
  if pg_temp.fails('update public.donations set amount = 1', 'cannot be changed') and pg_temp.fails('delete from public.music_rights_fund', 'cannot be changed') and pg_temp.fails('update public.operating_expenses set amount = 2', 'cannot be changed') then passes := passes + 1; else fails := fails || 'F26 books edited; '; end if;
  perform set_config('request.jwt.claims', json_build_object('sub', u1, 'role', 'authenticated')::text, true); set local role authenticated;
  select (select count(*) from public.donations) + (select count(*) from public.operating_expenses) + (select count(*) from public.funding_agreements) into n;
  if n = 0 and pg_temp.fails('select public.admin_funds(2026)', 'rights admins') and pg_temp.no('donation', '{"type":"individual","amount":1,"restriction":"none","reference":"Z1"}', 'rights admins') then passes := passes + 1; else fails := fails || 'F27 seen by others; '; end if;
  raise exception 'RESULT: % passed; FAILURES: %', passes, coalesce(nullif(fails, ''), 'none');
end
$$;
rollback;
