-- BARAK · Rights Phase 7 · Donations, spending and the Music Rights Fund
--
-- Bookkeeping for money received and spent elsewhere. Three pots in each currency:
--   general     gifts with no condition
--   purpose     gifts for something named by the giver, each spent only on that
--   rights      the Music Rights Fund: gifts for artists' rights, and general money moved in
-- Royalties can only be promised from the rights pot. Given for a purpose never becomes general.

-- Grants and sponsorships that were promised in writing. Money counts only when it arrives.
create table public.funding_agreements (
  id           uuid primary key default gen_random_uuid(),
  kind         text not null check (kind in ('grant', 'sponsorship')),
  funder       text not null check (char_length(funder) between 2 and 200),
  reference    text not null check (char_length(reference) between 2 and 120),
  currency     char(3) not null check (currency ~ '^[A-Z]{3}$'),
  promised     numeric(14,2) not null check (promised > 0),
  starts_on    date not null,
  ends_on      date check (ends_on >= starts_on),
  restriction  text not null check (restriction in ('none', 'music_rights', 'purpose')),
  purpose      text,
  conditions   text,
  created_by   uuid not null,
  created_at   timestamptz not null default now(),
  constraint agreement_purpose check ((restriction = 'purpose') = (purpose is not null))
);
create unique index funding_agreements_once on public.funding_agreements (lower(funder), lower(reference));

create table public.donations (
  id            uuid primary key default gen_random_uuid(),
  number        integer not null unique check (number > 0), -- 1, 2, 3 with no gaps
  received_on   date not null,
  kind          text not null check (kind in ('individual', 'church', 'ministry', 'foundation')),
  giver         text check (char_length(giver) between 1 and 200),
  agreement_id  uuid references public.funding_agreements(id) on delete restrict,
  currency      char(3) not null check (currency ~ '^[A-Z]{3}$'),
  amount        numeric(14,2) not null check (amount <> 0),
  fee           numeric(14,2) not null default 0,
  restriction   text not null check (restriction in ('none', 'music_rights', 'purpose')),
  purpose       text check (char_length(purpose) between 3 and 500),
  method        text not null check (char_length(method) between 2 and 60),
  reference     text not null check (char_length(reference) between 2 and 120),
  note          text,
  reverses      uuid unique references public.donations(id) on delete restrict,
  created_by    uuid not null,
  created_at    timestamptz not null default now(),
  constraint donation_purpose check ((restriction = 'purpose') = (purpose is not null)),
  constraint donation_fee check (abs(fee) < abs(amount) and fee * amount >= 0),
  constraint donation_reversal check ((amount < 0) = (reverses is not null))
);
create unique index donations_once on public.donations (lower(method), lower(reference)) where reverses is null;
create index donations_agreement_idx on public.donations (agreement_id);

-- Running costs. Royalties are never written here.
create table public.operating_expenses (
  id            uuid primary key default gen_random_uuid(),
  spent_on      date not null,
  category      text not null check (category in ('hosting', 'people', 'legal', 'outreach', 'equipment', 'bank', 'other')),
  description   text not null check (char_length(description) between 3 and 500),
  paid_to       text not null check (char_length(paid_to) between 1 and 200),
  donation_id   uuid references public.donations(id) on delete restrict,
  currency      char(3) not null check (currency ~ '^[A-Z]{3}$'),
  amount        numeric(14,2) not null check (amount <> 0),
  reference     text not null check (char_length(reference) between 2 and 120),
  note          text,
  reverses      uuid unique references public.operating_expenses(id) on delete restrict,
  created_by    uuid not null,
  created_at    timestamptz not null default now(),
  constraint expense_reversal check ((amount < 0) = (reverses is not null))
);
create unique index operating_expenses_once on public.operating_expenses (lower(paid_to), lower(reference)) where reverses is null;
create index operating_expenses_donation_idx on public.operating_expenses (donation_id);

-- The most general money that may be moved to artists' rights in a year.
create table public.fund_budgets (
  year        integer not null check (year between 2020 and 2200),
  currency    char(3) not null check (currency ~ '^[A-Z]{3}$'),
  amount      numeric(14,2) not null check (amount >= 0),
  updated_by  uuid not null,
  updated_at  timestamptz not null default now(),
  primary key (year, currency)
);

create table public.music_rights_fund (
  id            uuid primary key default gen_random_uuid(),
  moved_on      date not null,
  kind          text not null check (kind in ('allocate', 'return', 'exchange', 'reserve', 'release')),
  pot           text check (pot in ('general', 'rights')),
  agreement_id  uuid references public.licence_agreements(id) on delete restrict,
  currency      char(3) not null check (currency ~ '^[A-Z]{3}$'),
  amount        numeric(14,2) not null check (amount > 0),
  to_currency   char(3) check (to_currency ~ '^[A-Z]{3}$' and to_currency <> currency),
  to_amount     numeric(14,2) check (to_amount > 0),
  reason        text not null check (char_length(reason) between 5 and 500),
  created_by    uuid not null,
  created_at    timestamptz not null default now(),
  constraint move_exchange check ((kind = 'exchange') = (pot is not null and to_currency is not null and to_amount is not null)),
  constraint move_guarantee check ((kind in ('reserve', 'release')) = (agreement_id is not null))
);
create index music_rights_fund_agreement_idx on public.music_rights_fund (agreement_id);

do $$
declare t text;
begin
  foreach t in array array['donations', 'operating_expenses', 'music_rights_fund'] loop
    execute format('create trigger keep_books before update or delete on public.%I for each row execute function private.keep_books()', t);
    execute format('create trigger keep_books_all before truncate on public.%I execute function private.keep_books()', t);
  end loop;
  foreach t in array array['funding_agreements', 'donations', 'operating_expenses', 'fund_budgets', 'music_rights_fund'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
    execute format('grant all on public.%I to service_role', t);
    execute format('grant select on public.%I to authenticated', t);
    execute format('create policy rights_admin_read on public.%I for select to authenticated using ((select private.is_rights_admin()))', t);
  end loop;
end
$$;

-- ---------------------------------------------------------------------------
-- What each pot holds
-- ---------------------------------------------------------------------------
-- A guarantee's own money, less what has already been paid out of it.
create or replace function private.fund_reserves()
returns table (agreement_id uuid, currency char(3), amount numeric) language sql stable security definer set search_path = ''
as $$
  select m.agreement_id, m.currency, greatest(0, sum(case m.kind when 'reserve' then m.amount else -m.amount end)
      - coalesce((select sum(l.source_amount) from public.royalty_line_items l where l.agreement_id = m.agreement_id and l.kind = 'guarantee' and l.source_currency = m.currency), 0))
    from public.music_rights_fund m where m.kind in ('reserve', 'release') group by 1, 2;
$$;

create or replace function private.fund_pots()
returns table (currency char(3), general numeric, purpose numeric, rights numeric, owed numeric, set_aside numeric, reserved numeric, free numeric)
language sql stable security definer set search_path = ''
as $$
  with x as (
    select d.currency c, case d.restriction when 'none' then 'g' when 'purpose' then 'p' else 'r' end k, d.amount - d.fee a from public.donations d
    union all select e.currency, case when e.donation_id is null then 'g' else 'p' end, -e.amount from public.operating_expenses e
    union all select m.currency, 'g', case m.kind when 'allocate' then -m.amount else m.amount end from public.music_rights_fund m where m.kind in ('allocate', 'return')
    union all select m.currency, 'r', case m.kind when 'allocate' then m.amount else -m.amount end from public.music_rights_fund m where m.kind in ('allocate', 'return')
    union all select m.currency, left(m.pot, 1), -m.amount from public.music_rights_fund m where m.kind = 'exchange'
    union all select m.to_currency, left(m.pot, 1), m.to_amount from public.music_rights_fund m where m.kind = 'exchange'
    union all select l.source_currency, 'o', l.source_amount from public.royalty_line_items l
    union all select p.currency, 's', p.amount from public.royalty_pools p where not exists (select 1 from public.royalty_months m where m.month = p.month)
    union all select r.currency, 'v', r.amount from private.fund_reserves() r),
  y as (select c, coalesce(sum(a) filter (where k = 'g'), 0) g, coalesce(sum(a) filter (where k = 'p'), 0) p, coalesce(sum(a) filter (where k = 'r'), 0) r, coalesce(sum(a) filter (where k = 'o'), 0) o,
          coalesce(sum(a) filter (where k = 's'), 0) s, coalesce(sum(a) filter (where k = 'v'), 0) v from x group by 1)
  select c, g, p, r, o, s, v, r - o - s - v from y;
$$;
create or replace function private.fund_free(p_currency char(3))
returns numeric language sql stable security definer set search_path = ''
as $$ select coalesce((select free from private.fund_pots() where currency = p_currency), 0); $$;

-- ---------------------------------------------------------------------------
-- Royalties may not go beyond the fund
-- ---------------------------------------------------------------------------
create or replace function private.fund_guard()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  perform pg_advisory_xact_lock(hashtextextended('funds', 0));
  if private.fund_free(case tg_table_name when 'royalty_pools' then to_jsonb(new)->>'currency' else to_jsonb(new)->>'source_currency' end) < 0 then raise exception 'not enough in the fund'; end if;
  return null;
end;
$$;
create trigger fund_guard after insert or update on public.royalty_pools for each row execute function private.fund_guard();
create trigger fund_guard after insert on public.royalty_line_items for each row when (new.kind = 'correction' and new.amount > 0) execute function private.fund_guard();

alter function private.royalty_problems(date) rename to royalty_problems_without_funds;
create or replace function private.royalty_problems(p_month date)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare out_ jsonb := private.royalty_problems_without_funds(p_month);
begin
  if out_ @> '[{"code":"closed"}]' then return out_; end if;
  -- Everything this month would add, less what was already put aside for it.
  select out_ || coalesce(jsonb_agg(jsonb_build_object('code', 'funds', 'what', x.c, 'short', x.short)), '[]') into out_ from (
    select l.source_currency c, sum(l.source_amount) - private.fund_free(l.source_currency)
        - coalesce((select sum(p.amount) from public.royalty_pools p where p.month = p_month and p.currency = l.source_currency), 0)
        - coalesce((select sum(least(r.amount, g.a)) from (select agreement_id, sum(source_amount) a from private.royalty_lines(p_month) where kind = 'guarantee' and source_currency = l.source_currency group by 1) g
            join private.fund_reserves() r on r.agreement_id = g.agreement_id and r.currency = l.source_currency), 0) short
      from private.royalty_lines(p_month) l group by 1) x where x.short > 0;
  -- A guarantee needs its money put aside from the start, not only when it falls due.
  select out_ || coalesce(jsonb_agg(jsonb_build_object('code', 'reserve', 'what', a.reference)), '[]') into out_
    from public.licence_agreements a
    join lateral (select * from public.royalty_terms t where t.agreement_id = a.id and t.starts_month <= p_month order by t.starts_month desc limit 1) t on true
   where a.financial_model = 'minimum_guarantee' and a.status in ('verified', 'expired') and a.starts_on < p_month + interval '1 month' and coalesce(a.ends_on, 'infinity'::date) >= p_month
     and coalesce((select r.amount from private.fund_reserves() r where r.agreement_id = a.id and r.currency = t.currency), 0) < t.annual_amount
       - coalesce((select sum(l.source_amount) from public.royalty_line_items l where l.agreement_id = a.id and l.kind in ('pool', 'guarantee')
           and l.month >= date_trunc('month', a.starts_on + make_interval(years => greatest(0, extract(year from age(p_month + interval '1 month - 1 day', a.starts_on))::int)))), 0);
  return out_;
end;
$$;

-- ---------------------------------------------------------------------------
-- What a rights admin can do
-- ---------------------------------------------------------------------------
create or replace function public.admin_fund_add(p_kind text, p jsonb)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare v_me uuid := private.royalty_admin(); v_id uuid; a public.funding_agreements; d public.donations; t record; v_cur char(3) := upper(p->>'currency'); v_n numeric := (p->>'amount')::numeric; v_day date := (p->>'day')::date; v_year integer; v_left numeric;
begin
  perform pg_advisory_xact_lock(hashtextextended('funds', 0));
  if p_kind not in ('agreement', 'budget') and (v_day is null or v_day > (now() at time zone 'UTC')::date + 1) then raise exception 'check the date'; end if;
  if p_kind <> 'budget' and coalesce(v_n, 0) <= 0 then raise exception 'check the amount'; end if;
  select coalesce(max(x.general), 0) general, coalesce(max(x.free), 0) free into t from private.fund_pots() x where x.currency = v_cur;
  if p_kind = 'agreement' then
    insert into public.funding_agreements (kind, funder, reference, currency, promised, starts_on, ends_on, restriction, purpose, conditions, created_by)
      values (p->>'type', btrim(p->>'who'), btrim(p->>'reference'), v_cur, v_n, v_day, (p->>'ends')::date, p->>'restriction', case when p->>'restriction' = 'purpose' then btrim(p->>'purpose') end, nullif(btrim(p->>'conditions'), ''), v_me) returning id into v_id;
  elsif p_kind = 'donation' then
    if nullif(p->>'agreement', '') is not null then
      select * into a from public.funding_agreements where id = (p->>'agreement')::uuid;
      if a.id is null or a.currency <> v_cur then raise exception 'check the agreement'; end if;
      -- The giver's written conditions decide, not whoever types it in.
      p := p || jsonb_build_object('restriction', a.restriction, 'purpose', a.purpose, 'who', a.funder);
    end if;
    insert into public.donations (number, received_on, kind, giver, agreement_id, currency, amount, fee, restriction, purpose, method, reference, note, created_by)
      values ((select coalesce(max(number), 0) + 1 from public.donations), v_day, p->>'type', nullif(btrim(p->>'who'), ''), a.id, v_cur, v_n, coalesce((p->>'fee')::numeric, 0), p->>'restriction', case when p->>'restriction' = 'purpose' then btrim(p->>'purpose') end, btrim(p->>'method'), btrim(p->>'reference'), nullif(btrim(p->>'note'), ''), v_me) returning id into v_id;
  elsif p_kind = 'expense' then
    if nullif(p->>'donation', '') is not null then
      select * into d from public.donations where id = (p->>'donation')::uuid and restriction = 'purpose' and reverses is null;
      if d.id is null or d.currency <> v_cur or exists (select 1 from public.donations r where r.reverses = d.id) then raise exception 'check the gift'; end if;
      select d.amount - d.fee - coalesce(sum(amount), 0) into v_left from public.operating_expenses where donation_id = d.id;
    else v_left := t.general; end if;
    if v_n > v_left then raise exception 'more than is there'; end if;
    insert into public.operating_expenses (spent_on, category, description, paid_to, donation_id, currency, amount, reference, created_by)
      values (v_day, p->>'type', btrim(p->>'note'), btrim(p->>'who'), d.id, v_cur, v_n, btrim(p->>'reference'), v_me) returning id into v_id;
  elsif p_kind = 'budget' then
    if coalesce(v_n, -1) < 0 then raise exception 'check the amount'; end if;
    insert into public.fund_budgets (year, currency, amount, updated_by) values ((p->>'year')::int, v_cur, v_n, v_me) on conflict (year, currency) do update set amount = excluded.amount, updated_by = excluded.updated_by, updated_at = now();
  elsif p_kind in ('allocate', 'return', 'exchange', 'reserve', 'release') then
    v_year := extract(year from v_day);
    if p_kind = 'allocate' then
      if v_n > t.general then raise exception 'more than is there'; end if;
      select coalesce(sum(case kind when 'allocate' then amount else -amount end), 0) into v_left from public.music_rights_fund where kind in ('allocate', 'return') and currency = v_cur and extract(year from moved_on) = v_year;
      if v_left + v_n > coalesce((select amount from public.fund_budgets where year = v_year and currency = v_cur), 0) then raise exception 'over the budget'; end if;
    elsif p_kind = 'return' then
      -- Only money that came from the general pot can go back to it.
      select coalesce(sum(case kind when 'allocate' then amount else -amount end), 0) into v_left from public.music_rights_fund where kind in ('allocate', 'return') and currency = v_cur;
      if v_n > least(v_left, t.free) then raise exception 'more than is there'; end if;
    elsif p_kind = 'exchange' then
      if v_n > (case p->>'pot' when 'general' then t.general else t.free end) then raise exception 'more than is there'; end if;
    elsif not exists (select 1 from public.licence_agreements where id = (p->>'agreement')::uuid and financial_model = 'minimum_guarantee') then raise exception 'check the agreement';
    elsif p_kind = 'reserve' then if v_n > t.free then raise exception 'more than is there'; end if;
    elsif v_n > coalesce((select amount from private.fund_reserves() where agreement_id = (p->>'agreement')::uuid and currency = v_cur), 0) then raise exception 'more than is there'; end if;
    insert into public.music_rights_fund (moved_on, kind, pot, agreement_id, currency, amount, to_currency, to_amount, reason, created_by)
      values (v_day, p_kind, case when p_kind = 'exchange' then p->>'pot' end, case when p_kind in ('reserve', 'release') then (p->>'agreement')::uuid end, v_cur, v_n,
        case when p_kind = 'exchange' then upper(p->>'to_currency') end, case when p_kind = 'exchange' then (p->>'to_amount')::numeric end, btrim(p->>'note'), v_me) returning id into v_id;
  else raise exception 'unknown'; end if;
  perform private.royalty_log('fund.' || p_kind, 'fund', v_id, p);
  return v_id;
end;
$$;

-- A gift that bounced or a payment that failed. The first record stays, with its opposite beside it.
create or replace function public.admin_fund_undo(p_kind text, p_id uuid, p_why text)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_me uuid := private.royalty_admin(); n integer;
begin
  perform pg_advisory_xact_lock(hashtextextended('funds', 0));
  if char_length(btrim(coalesce(p_why, ''))) < 5 then raise exception 'say why'; end if;
  if p_kind = 'donation' then
    if exists (select 1 from public.operating_expenses where donation_id = p_id having sum(amount) > 0) then raise exception 'already spent'; end if;
    insert into public.donations (number, received_on, kind, giver, agreement_id, currency, amount, fee, restriction, purpose, method, reference, note, reverses, created_by)
      select (select max(number) + 1 from public.donations), (now() at time zone 'UTC')::date, kind, giver, agreement_id, currency, -amount, -fee, restriction, purpose, method, reference, btrim(p_why), id, v_me from public.donations where id = p_id and reverses is null;
  else
    insert into public.operating_expenses (spent_on, category, description, paid_to, donation_id, currency, amount, reference, note, reverses, created_by)
      select (now() at time zone 'UTC')::date, category, description, paid_to, donation_id, currency, -amount, reference, btrim(p_why), id, v_me from public.operating_expenses where id = p_id and reverses is null;
  end if;
  get diagnostics n = row_count;
  if n = 0 then raise exception 'not found'; end if;
  perform private.royalty_log('fund.undone', p_kind, p_id, jsonb_build_object('why', p_why));
end;
$$;

create or replace function public.admin_funds(p_year integer)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare a date := make_date(p_year, 1, 1); b date := make_date(p_year, 12, 31);
begin
  perform private.royalty_admin();
  return jsonb_build_object('year', p_year,
    'pots', coalesce((select jsonb_agg(to_jsonb(x) order by x.currency) from private.fund_pots() x), '[]'),
    -- What artists and societies are still owed, and have been paid, in their own currencies.
    'royalties', coalesce((select jsonb_agg(jsonb_build_object('currency', c, 'unpaid', e - g, 'paid', g, 'paid_year', gy) order by c) from (
      select c, sum(e) e, sum(g) g, sum(gy) gy from (select currency c, amount e, 0 g, 0 gy from public.royalty_line_items union all select currency, 0, gross, case when paid_on between a and b then gross else 0 end from public.royalty_payments) z group by 1) y), '[]'),
    'income', coalesce((select jsonb_agg(to_jsonb(x)) from (select currency, kind, restriction, sum(amount) amount, sum(fee) fee, count(*) filter (where reverses is null) gifts from public.donations where received_on between a and b group by 1, 2, 3 order by 1, 2, 3) x), '[]'),
    'spending', coalesce((select jsonb_agg(to_jsonb(x)) from (select currency, category, sum(amount) amount from public.operating_expenses where spent_on between a and b group by 1, 2 order by 1, 3 desc) x), '[]'),
    'budgets', coalesce((select jsonb_agg(jsonb_build_object('currency', f.currency, 'amount', f.amount, 'used', coalesce((select sum(case m.kind when 'allocate' then m.amount else -m.amount end) from public.music_rights_fund m
        where m.kind in ('allocate', 'return') and m.currency = f.currency and m.moved_on between a and b), 0)) order by f.currency) from public.fund_budgets f where f.year = p_year), '[]'),
    'agreements', coalesce((select jsonb_agg(to_jsonb(f) - 'created_by' || jsonb_build_object('received', coalesce((select sum(amount) from public.donations d where d.agreement_id = f.id), 0)) order by f.starts_on desc) from public.funding_agreements f), '[]'),
    'purposes', coalesce((select jsonb_agg(x.o) from (select jsonb_build_object('id', d.id, 'who', d.giver, 'purpose', d.purpose, 'currency', d.currency, 'left', d.amount - d.fee - coalesce((select sum(e.amount) from public.operating_expenses e where e.donation_id = d.id), 0)) o
      from public.donations d where d.restriction = 'purpose' and d.reverses is null and not exists (select 1 from public.donations r where r.reverses = d.id) order by d.received_on) x where (x.o->>'left')::numeric > 0), '[]'),
    'guarantees', coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'reference', l.reference, 'who', h.legal_name, 'annual', t.annual_amount, 'currency', t.currency, 'reserved', coalesce((select r.amount from private.fund_reserves() r where r.agreement_id = l.id and r.currency = t.currency), 0)))
      from public.licence_agreements l join public.rights_holders h on h.id = l.licensor_id left join lateral (select * from public.royalty_terms t where t.agreement_id = l.id order by t.starts_month desc limit 1) t on true
      where l.financial_model = 'minimum_guarantee' and l.status in ('verified', 'expired', 'terminated')), '[]'),
    'donations', coalesce((select jsonb_agg(x.o) from (select to_jsonb(d) - 'created_by' - 'created_at' || jsonb_build_object('undone', exists (select 1 from public.donations r where r.reverses = d.id)) o from public.donations d where d.received_on between a and b order by d.received_on desc, d.number desc limit 500) x), '[]'),
    'expenses', coalesce((select jsonb_agg(x.o) from (select to_jsonb(e) - 'created_by' - 'created_at' || jsonb_build_object('undone', exists (select 1 from public.operating_expenses r where r.reverses = e.id)) o from public.operating_expenses e where e.spent_on between a and b order by e.spent_on desc, e.created_at desc limit 500) x), '[]'),
    'moves', coalesce((select jsonb_agg(x.o) from (select to_jsonb(m) - 'created_by' - 'created_at' || jsonb_build_object('agreement', (select reference from public.licence_agreements where id = m.agreement_id)) o from public.music_rights_fund m where m.moved_on between a and b order by m.moved_on desc, m.created_at desc limit 500) x), '[]'));
end;
$$;

revoke all on all functions in schema private from public, anon;
revoke all on function public.admin_fund_add(text, jsonb), public.admin_fund_undo(text, uuid, text), public.admin_funds(integer) from public, anon, authenticated;
grant execute on function public.admin_fund_add(text, jsonb), public.admin_fund_undo(text, uuid, text), public.admin_funds(integer) to authenticated, service_role;
