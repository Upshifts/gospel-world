-- BARAK · Rights Phase 6 · Counted plays, royalty calculations, statements and payments
--
-- Nothing here has a built-in rate. Every amount comes from terms entered from a signed agreement,
-- money recorded as funded, and plays that were checked. A closed month is never edited:
-- mistakes are put right with a visible correction.

-- ---------------------------------------------------------------------------
-- 1. Online plays. One signed ticket per play, given out with the song's link.
-- ---------------------------------------------------------------------------
alter table public.stream_events
  add column ticket uuid not null unique,
  add column listened_ms integer not null check (listened_ms >= 0),
  add column reason text,
  add column counted_month date;
create index stream_events_session_idx on public.stream_events (session_hash, song_id, started_at);
create index stream_events_open_idx on public.stream_events (started_at) where qualified and counted_month is null;
alter table public.offline_plays add column counted_month date;
create index offline_plays_open_idx on public.offline_plays (started_at) where valid and counted_month is null;

create or replace function public.record_stream(p_ticket uuid, p_song uuid, p_country text, p_issued timestamptz, p_ms integer, p_session text)
returns boolean language plpgsql security definer set search_path = ''
as $$
declare v_len integer; why text; v_country char(2);
begin
  select duration_ms into v_len from public.songs where id = p_song;
  if not found or p_ms < 5000 then return false; end if;
  select iso_alpha2 into v_country from public.countries where iso_alpha2 = p_country;
  perform pg_advisory_xact_lock(hashtextextended('heard' || p_session, 0));
  if p_ms < 30000 then why := 'too short';
  elsif p_ms > v_len + 15000 then why := 'longer than the song';
  elsif now() - p_issued < make_interval(secs => p_ms / 1000.0 - 3) then why := 'longer than the time that passed';
  elsif now() - p_issued > interval '12 hours' then why := 'ticket too old';
  elsif v_country is null then why := 'country unknown';
  elsif (select count(*) from public.stream_events where session_hash = p_session and song_id = p_song and qualified and started_at > now() - interval '1 day') >= 20 then why := 'too many repeats';
  elsif (select count(*) from public.stream_events where session_hash = p_session and qualified and started_at > now() - interval '1 day') >= 1000 then why := 'too many plays';
  end if;
  insert into public.stream_events (ticket, song_id, country_code, started_at, listened_ms, qualified, reason, session_hash)
    values (p_ticket, p_song, v_country, now() - make_interval(secs => p_ms / 1000.0), p_ms, why is null, why, p_session) on conflict (ticket) do nothing;
  return found and why is null;
end;
$$;

-- Downloads that an agreement charges for. No listener is named, so deleting an account changes nothing here.
create table public.download_uses (
  id            uuid primary key,
  song_id       uuid not null references public.songs(id) on delete cascade,
  country_code  char(2) references public.countries(iso_alpha2),
  at            timestamptz not null default now(),
  counted_month date
);
create index download_uses_song_idx on public.download_uses (song_id);
create or replace function private.on_paid_download()
returns trigger language plpgsql security definer set search_path = ''
as $$ begin insert into public.download_uses (id, song_id, country_code, at) values (new.id, new.song_id, new.country_code, new.licence_issued_at); return null; end; $$;
create trigger paid_download after insert on public.downloads for each row when (new.fee_applies) execute function private.on_paid_download();

-- ---------------------------------------------------------------------------
-- 2. What is agreed, what is funded, who is paid
-- ---------------------------------------------------------------------------
create table public.royalty_terms (
  id                   uuid primary key default gen_random_uuid(),
  agreement_id         uuid not null references public.licence_agreements(id) on delete restrict,
  starts_month         date not null check (extract(day from starts_month) = 1),
  currency             char(3) not null check (currency ~ '^[A-Z]{3}$'),
  pool                 text not null default 'main' check (pool ~ '^[a-z0-9-]{1,40}$'),
  master_percent       numeric(6,3) check (master_percent between 0 and 100),
  performer_percent    numeric(6,3) check (performer_percent between 0 and 100),
  composition_percent  numeric(6,3) check (composition_percent between 0 and 100),
  income_percent       numeric(6,3) check (income_percent > 0 and income_percent <= 100),
  annual_amount        numeric(14,2) check (annual_amount > 0),
  per_play             numeric(14,6) check (per_play > 0),
  per_download         numeric(14,6) check (per_download > 0),
  guarantee_funding    text check (char_length(guarantee_funding) between 5 and 500),
  count_offline        boolean not null default true,
  min_seconds          integer not null default 30 check (min_seconds between 30 and 600),
  deductions           jsonb not null default '[]' check (jsonb_typeof(deductions) = 'array'),
  source               text not null check (char_length(source) between 5 and 1000),
  created_by           uuid not null,
  created_at           timestamptz not null default now(),
  unique (agreement_id, starts_month)
);

-- Who receives money, in which currency. Never bank details.
create table public.royalty_payees (
  rights_holder_id     uuid primary key references public.rights_holders(id) on delete restrict,
  currency             char(3) not null check (currency ~ '^[A-Z]{3}$'),
  min_payout           numeric(14,2) not null default 0 check (min_payout >= 0),
  withholding_percent  numeric(6,3) not null default 0 check (withholding_percent >= 0 and withholding_percent < 100),
  withholding_note     text,
  updated_at           timestamptz not null default now(),
  constraint withholding_needs_reason check (withholding_percent = 0 or char_length(withholding_note) >= 5)
);

create table public.royalty_pools (
  month       date not null check (extract(day from month) = 1),
  pool        text not null default 'main' check (pool ~ '^[a-z0-9-]{1,40}$'),
  currency    char(3) not null check (currency ~ '^[A-Z]{3}$'),
  amount      numeric(14,2) not null check (amount >= 0),
  funding     text not null check (char_length(funding) between 5 and 500),
  created_by  uuid not null,
  created_at  timestamptz not null default now(),
  primary key (month, pool)
);

-- The income a negotiated share is taken from, as the agreement defines it.
create table public.royalty_income (
  agreement_id  uuid not null references public.licence_agreements(id) on delete restrict,
  month         date not null check (extract(day from month) = 1),
  amount        numeric(14,2) not null check (amount >= 0),
  source        text not null check (char_length(source) between 5 and 500),
  created_by    uuid not null,
  created_at    timestamptz not null default now(),
  primary key (agreement_id, month)
);

create table public.exchange_rates (
  from_currency  char(3) not null check (from_currency ~ '^[A-Z]{3}$'),
  to_currency    char(3) not null check (to_currency ~ '^[A-Z]{3}$' and to_currency <> from_currency),
  day            date not null,
  rate           numeric(20,10) not null check (rate > 0),
  source         text not null check (char_length(source) between 3 and 300),
  created_by     uuid not null,
  created_at     timestamptz not null default now(),
  primary key (from_currency, to_currency, day)
);

-- ---------------------------------------------------------------------------
-- 3. The books
-- ---------------------------------------------------------------------------
create table public.royalty_months (
  month      date primary key check (extract(day from month) = 1),
  plays      integer not null,
  closed_by  uuid not null,
  closed_at  timestamptz not null default now()
);

create table public.royalty_statements (
  id                uuid primary key default gen_random_uuid(),
  number            text not null unique,
  rights_holder_id  uuid not null references public.rights_holders(id) on delete restrict,
  quarter           date not null check (extract(day from quarter) = 1 and extract(month from quarter) in (1, 4, 7, 10)),
  currency          char(3) not null,
  opening           numeric(18,6) not null,
  earned            numeric(18,6) not null,
  deducted          numeric(18,6) not null,
  corrected         numeric(18,6) not null,
  paid              numeric(18,6) not null,
  closing           numeric(18,6) not null,
  issued_by         uuid not null,
  issued_at         timestamptz not null default now(),
  unique (rights_holder_id, quarter),
  constraint statement_adds_up check (closing = opening + earned + deducted + corrected - paid)
);

create table public.royalty_line_items (
  id                uuid primary key default gen_random_uuid(),
  month             date not null check (extract(day from month) = 1),
  kind              text not null check (kind in ('pool', 'per_play', 'download_fee', 'annual_fee', 'society_fee', 'income_share', 'guarantee', 'deduction', 'correction')),
  rights_holder_id  uuid not null references public.rights_holders(id) on delete restrict,
  agreement_id      uuid references public.licence_agreements(id) on delete restrict,
  track_right_id    uuid references public.track_rights(id) on delete restrict,
  recording_id      uuid references public.recordings(id) on delete restrict,
  right_type        text,
  plays             integer,
  pool_plays        integer,
  percent           numeric(9,6),
  source_amount     numeric(18,6) not null,
  source_currency   char(3) not null,
  rate              numeric(20,10) not null,
  amount            numeric(18,6) not null,
  currency          char(3) not null,
  note              text,
  corrects          uuid references public.royalty_line_items(id) on delete restrict,
  statement_id      uuid references public.royalty_statements(id) on delete restrict,
  created_by        uuid not null,
  created_at        timestamptz not null default now(),
  constraint correction_says_why check (kind <> 'correction' or char_length(note) >= 5)
);
-- The same entitlement cannot be written twice for a month.
create unique index royalty_once on public.royalty_line_items (month, kind, agreement_id, track_right_id, recording_id, note) nulls not distinct where kind <> 'correction';
create index royalty_lines_holder_idx on public.royalty_line_items (rights_holder_id, month);
create index royalty_lines_agreement_idx on public.royalty_line_items (agreement_id);
create index royalty_lines_statement_idx on public.royalty_line_items (statement_id);

create table public.royalty_payments (
  id                uuid primary key default gen_random_uuid(),
  rights_holder_id  uuid not null references public.rights_holders(id) on delete restrict,
  paid_on           date not null,
  currency          char(3) not null,
  gross             numeric(14,2) not null check (gross <> 0),
  withheld          numeric(14,2) not null default 0,
  net               numeric(14,2) not null,
  method            text not null check (char_length(method) between 2 and 60),
  reference         text not null check (char_length(reference) between 2 and 120),
  note              text,
  reverses          uuid unique references public.royalty_payments(id) on delete restrict,
  statement_id      uuid references public.royalty_statements(id) on delete restrict,
  created_by        uuid not null,
  created_at        timestamptz not null default now(),
  constraint payment_adds_up check (net = gross - withheld),
  constraint only_reversals_are_negative check ((gross < 0) = (reverses is not null))
);
create unique index royalty_payment_once on public.royalty_payments (rights_holder_id, lower(reference)) where reverses is null;
create index royalty_payments_statement_idx on public.royalty_payments (statement_id);

create or replace function private.keep_books()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' and tg_table_name in ('royalty_line_items', 'royalty_payments') then
    if (to_jsonb(old)->>'statement_id') is null and to_jsonb(new) - 'statement_id' = to_jsonb(old) - 'statement_id' then return new; end if;
  end if;
  raise exception 'closed records cannot be changed; add a correction';
end;
$$;
do $$
declare t text;
begin
  foreach t in array array['royalty_months', 'royalty_statements', 'royalty_line_items', 'royalty_payments'] loop
    execute format('create trigger keep_books before update or delete on public.%I for each row execute function private.keep_books()', t);
    execute format('create trigger keep_books_all before truncate on public.%I execute function private.keep_books()', t);
  end loop;
  foreach t in array array['royalty_months', 'royalty_statements', 'royalty_line_items', 'royalty_payments', 'royalty_terms', 'royalty_payees', 'royalty_pools', 'royalty_income', 'exchange_rates', 'download_uses'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
    execute format('grant all on public.%I to service_role', t);
    execute format('grant select on public.%I to authenticated', t);
    execute format('create policy rights_admin_read on public.%I for select to authenticated using ((select private.is_rights_admin()))', t);
  end loop;
end
$$;

-- ---------------------------------------------------------------------------
-- 4. The calculation
-- ---------------------------------------------------------------------------
create or replace function private.royalty_admin()
returns uuid language plpgsql stable security definer set search_path = ''
as $$ begin if auth.uid() is null or not private.is_rights_admin() then raise exception 'rights admins only'; end if; return auth.uid(); end; $$;

create or replace function private.royalty_log(p_action text, p_entity text, p_id uuid, p_after jsonb)
returns void language sql security definer set search_path = ''
as $$ insert into public.admin_audit_log (actor_id, action, entity, entity_id, after) values (auth.uid(), p_action, p_entity, p_id, p_after); $$;

-- The latest rate from the last 45 days of the month, in either direction.
create or replace function private.exchange(p_from char(3), p_to char(3), p_end date)
returns numeric language sql stable security definer set search_path = ''
as $$
  select case when p_from = p_to then 1 else (select case when from_currency = p_from then rate else 1 / rate end from public.exchange_rates
    where ((from_currency = p_from and to_currency = p_to) or (from_currency = p_to and to_currency = p_from)) and day between p_end - 45 and p_end
    order by day desc, (from_currency = p_from) desc limit 1) end;
$$;

-- Every play not yet counted, with each permission that covers it on that day, in that country.
create or replace function private.royalty_uses(p_month date)
returns table (use_id text, kind text, recording_id uuid, track_right_id uuid, right_type text, composition_id uuid, share numeric, agreement_id uuid, holder uuid, model text, terms_id uuid)
language sql stable security definer set search_path = ''
as $$
  with e as (
    select 's' || s.id use_id, 'play' kind, s.song_id, s.country_code, s.started_at at_, s.listened_ms ms, false offline from public.stream_events s where s.qualified and s.counted_month is null and s.started_at < p_month + interval '1 month'
    union all select 'o' || o.id, 'play', o.song_id, o.country_code, o.started_at, o.listened_ms, true from public.offline_plays o where o.valid and o.counted_month is null and o.started_at < p_month + interval '1 month'
    union all select 'd' || d.id, 'download', d.song_id, d.country_code, d.at, null, true from public.download_uses d where d.counted_month is null and d.at < p_month + interval '1 month')
  select e.use_id, e.kind, so.recording_id, tr.id, tr.right_type, tr.composition_id,
         tr.share_percent / 100 / case when tr.composition_id is null then 1 else (select count(*) from public.recording_compositions rc where rc.recording_id = so.recording_id) end,
         a.id, a.licensor_id, a.financial_model, t.id
    from e join public.songs so on so.id = e.song_id
    join public.track_rights tr on tr.status = 'verified' and tr.streaming and (not e.offline or tr.offline_download)
     and (tr.recording_id = so.recording_id or tr.composition_id in (select rc.composition_id from public.recording_compositions rc where rc.recording_id = so.recording_id))
    join public.licence_agreements a on a.id = tr.agreement_id and a.financial_model <> 'none' and (a.status in ('verified', 'expired') or (a.status = 'terminated' and a.ends_on is not null))
     and (e.at_ at time zone 'UTC')::date between a.starts_on and coalesce(a.ends_on, 'infinity'::date)
     and not exists (select 1 from public.licence_territories lt where lt.agreement_id = a.id and lt.country_code = e.country_code and not lt.allowed)
     and (a.worldwide or exists (select 1 from public.licence_territories lt where lt.agreement_id = a.id and lt.country_code = e.country_code and lt.allowed))
    left join lateral (select * from public.royalty_terms x where x.agreement_id = a.id and x.starts_month <= p_month order by x.starts_month desc limit 1) t on true
   where t.id is null or (e.kind = 'download' and t.per_download is not null) or (e.kind = 'play' and e.ms >= t.min_seconds * 1000 and (t.count_offline or not e.offline));
$$;

create or replace function private.royalty_lines(p_month date)
returns table (kind text, holder uuid, agreement_id uuid, track_right_id uuid, recording_id uuid, right_type text, plays integer, pool_plays integer, percent numeric, source_amount numeric, source_currency char(3), note text)
language sql stable security definer set search_path = ''
as $$
  with u as materialized (select * from private.royalty_uses(p_month) where terms_id is not null),
  live as (select a.*, t.id terms_id, t.currency, t.annual_amount, t.income_percent, t.pool, (p_month + interval '1 month - 1 day')::date month_end
             from public.licence_agreements a join lateral (select * from public.royalty_terms x where x.agreement_id = a.id and x.starts_month <= p_month order by x.starts_month desc limit 1) t on true
            where a.status in ('verified', 'expired') or (a.status = 'terminated' and a.ends_on is not null)),
  tot as (select t.pool, count(distinct u.use_id)::int n from u join public.royalty_terms t on t.id = u.terms_id where u.kind = 'play' and u.model in ('revenue_pool', 'minimum_guarantee') group by 1),
  per as (select u.kind, u.model, u.holder, u.agreement_id, u.track_right_id, u.recording_id, u.right_type, u.terms_id, u.share, count(*)::int n from u group by 1, 2, 3, 4, 5, 6, 7, 8, 9),
  gross as (
    -- the pool's money x this track's part of all plays in the pool x the agreed percentage
    select 'pool' kind, p.holder, p.agreement_id, p.track_right_id, p.recording_id, p.right_type, p.n plays, tot.n pool_plays, round(x.pc * p.share, 6) percent, rp.amount * p.n / tot.n * x.pc / 100 * p.share amount, rp.currency, null::text note
      from per p join public.royalty_terms t on t.id = p.terms_id join tot on tot.pool = t.pool join public.royalty_pools rp on rp.month = p_month and rp.pool = t.pool
      cross join lateral (select coalesce(case p.right_type when 'master' then t.master_percent when 'performer' then t.performer_percent else t.composition_percent end, 0) pc) x
     where p.kind = 'play' and p.model in ('revenue_pool', 'minimum_guarantee') and x.pc > 0
    union all select 'per_play', p.holder, p.agreement_id, p.track_right_id, p.recording_id, p.right_type, p.n, null, round(p.share * 100, 6), t.per_play * p.n * p.share, t.currency, null
      from per p join public.royalty_terms t on t.id = p.terms_id where p.kind = 'play' and p.model in ('per_usage', 'society_fee') and t.per_play is not null
    union all select 'download_fee', p.holder, p.agreement_id, p.track_right_id, p.recording_id, p.right_type, p.n, null, round(p.share * 100, 6), t.per_download * p.n * p.share, t.currency, null
      from per p join public.royalty_terms t on t.id = p.terms_id where p.kind = 'download'
    -- a yearly amount is spread over the twelve months that start on the agreement's own day
    union all select case l.financial_model when 'society_fee' then 'society_fee' else 'annual_fee' end, l.licensor_id, l.id, null, null, null, null, null, null, l.annual_amount / 12, l.currency, null
      from live l where l.financial_model in ('fixed_annual_fee', 'society_fee') and l.annual_amount is not null
       and exists (select 1 from generate_series(0, 1200) k where l.starts_on + make_interval(months => k) between p_month and l.month_end and (l.starts_on + make_interval(months => k))::date <= coalesce(l.ends_on, 'infinity'::date))
    union all select 'income_share', l.licensor_id, l.id, null, null, null, null, null, l.income_percent, i.amount * l.income_percent / 100, l.currency, i.source
      from live l join public.royalty_income i on i.agreement_id = l.id and i.month = p_month where l.financial_model = 'revenue_share'),
  -- a guarantee is topped up once, in the month its contract year ends
  years as (select l.id, l.licensor_id, l.annual_amount, l.currency, (l.starts_on + make_interval(years => y))::date y_from, y, extract(day from l.starts_on) = 1 whole
              from live l cross join generate_series(0, 100) y where l.financial_model = 'minimum_guarantee' and l.annual_amount is not null
               and least((l.starts_on + make_interval(years => y + 1) - interval '1 day')::date, coalesce(l.ends_on, 'infinity'::date)) between p_month and l.month_end
               and l.starts_on + make_interval(years => y) <= coalesce(l.ends_on, 'infinity'::date)),
  topped as (select 'guarantee', y.licensor_id, y.id, null::uuid, null::uuid, null::text, null::int, null::int, null::numeric,
      y.annual_amount - coalesce((select sum(g.amount) from gross g where g.agreement_id = y.id), 0)
        - coalesce((select sum(li.source_amount) from public.royalty_line_items li where li.agreement_id = y.id and li.kind in ('pool', 'guarantee')
            and li.month >= date_trunc('month', y.y_from)::date + case when y.y = 0 or y.whole then interval '0' else interval '1 month' end), 0) amount, y.currency, 'Contract year from ' || y.y_from from years y),
  every as (select * from gross union all select * from topped where amount > 0)
  select e.kind, e.holder, e.agreement_id, e.track_right_id, e.recording_id, e.right_type, e.plays, e.pool_plays, e.percent, trunc(e.amount, 6), e.currency, e.note from every e
  union all
  select 'deduction', s.holder, s.agreement_id, null, null, null, null, null, (d->>'percent')::numeric, -trunc(s.amount * (d->>'percent')::numeric / 100, 6), s.currency, d->>'label'
    from (select e.holder, e.agreement_id, e.currency, sum(e.amount) amount from every e group by 1, 2, 3) s
    join live l on l.id = s.agreement_id join public.royalty_terms t on t.id = l.terms_id cross join jsonb_array_elements(t.deductions) d;
$$;

-- Everything that must be settled before a month can be closed.
create or replace function private.royalty_problems(p_month date)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare out_ jsonb := '[]'; v_end date := (p_month + interval '1 month - 1 day')::date; v_last date;
begin
  select max(month) into v_last from public.royalty_months;
  if v_last >= p_month then return '[{"code":"closed"}]'; end if;
  if v_last is not null and p_month <> v_last + interval '1 month' then out_ := out_ || jsonb_build_object('code', 'order', 'what', to_char(v_last + interval '1 month', 'YYYY-MM')); end if;
  -- Phones may stay offline for a week before they report their plays.
  if (now() at time zone 'UTC')::date <= v_end + 7 then out_ := out_ || jsonb_build_object('code', 'wait', 'what', v_end + 8); end if;
  select out_ || coalesce(jsonb_agg(jsonb_build_object('code', 'terms', 'what', a.reference, 'agreement', a.id)), '[]') into out_ from public.licence_agreements a
   where a.financial_model <> 'none' and a.status in ('verified', 'expired') and a.starts_on <= v_end and coalesce(a.ends_on, 'infinity'::date) >= p_month
     and not exists (select 1 from public.royalty_terms t where t.agreement_id = a.id and t.starts_month <= p_month);
  select out_ || coalesce(jsonb_agg(jsonb_build_object('code', 'income', 'what', a.reference, 'agreement', a.id)), '[]') into out_ from public.licence_agreements a
   where a.financial_model = 'revenue_share' and a.status in ('verified', 'expired') and a.starts_on <= v_end and coalesce(a.ends_on, 'infinity'::date) >= p_month
     and not exists (select 1 from public.royalty_income i where i.agreement_id = a.id and i.month = p_month);
  select out_ || coalesce(jsonb_agg(jsonb_build_object('code', 'pool', 'what', x.pool)), '[]') into out_ from (
    select distinct t.pool from private.royalty_uses(p_month) u join public.royalty_terms t on t.id = u.terms_id where u.kind = 'play' and u.model in ('revenue_pool', 'minimum_guarantee')
      and not exists (select 1 from public.royalty_pools p where p.month = p_month and p.pool = t.pool)) x;
  select out_ || coalesce(jsonb_agg(jsonb_build_object('code', 'pool_currency', 'what', x.reference)), '[]') into out_ from (
    select distinct a.reference from public.licence_agreements a join public.royalty_terms t on t.agreement_id = a.id join public.royalty_pools p on p.month = p_month and p.pool = t.pool
     where a.financial_model = 'minimum_guarantee' and a.status in ('verified', 'expired') and p.currency <> t.currency) x;
  -- More than all of one right, or more than all of a track's money, has been promised.
  select out_ || coalesce(jsonb_agg(jsonb_build_object('code', 'double', 'what', r.title)), '[]') into out_ from public.recordings r where r.id in (
    select u.recording_id from private.royalty_uses(p_month) u group by u.use_id, u.recording_id, u.right_type, u.composition_id having sum(u.share) > 1.0001
    union select u.recording_id from private.royalty_uses(p_month) u join public.royalty_terms t on t.id = u.terms_id where u.kind = 'play' and u.model in ('revenue_pool', 'minimum_guarantee')
      group by u.use_id, u.recording_id having sum(u.share * coalesce(case u.right_type when 'master' then t.master_percent when 'performer' then t.performer_percent else t.composition_percent end, 0)) > 100.01);
  select out_ || coalesce(jsonb_agg(distinct jsonb_build_object('code', case when p.rights_holder_id is null then 'payee' else 'rate' end, 'what', case when p.rights_holder_id is null then h.legal_name else l.source_currency || ' → ' || p.currency end)), '[]') into out_
    from private.royalty_lines(p_month) l join public.rights_holders h on h.id = l.holder left join public.royalty_payees p on p.rights_holder_id = l.holder
   where p.rights_holder_id is null or private.exchange(l.source_currency, p.currency, v_end) is null;
  return out_;
end;
$$;

-- What is owed, and the part held back while a song is disputed.
create or replace function private.royalty_balance(p_holder uuid)
returns table (balance numeric, held numeric) language sql stable security definer set search_path = ''
as $$
  select coalesce((select sum(amount) from public.royalty_line_items where rights_holder_id = p_holder), 0) - coalesce((select sum(gross) from public.royalty_payments where rights_holder_id = p_holder), 0),
    coalesce((select sum(li.amount) from public.royalty_line_items li where li.rights_holder_id = p_holder and li.amount > 0 and exists (select 1 from public.copyright_claims c
      where c.blocking and c.status in ('open', 'investigating', 'counter_notice', 'upheld') and (c.recording_id = li.recording_id or c.composition_id in (select rc.composition_id from public.recording_compositions rc where rc.recording_id = li.recording_id)))), 0);
$$;

-- ---------------------------------------------------------------------------
-- 5. What a rights admin can do
-- ---------------------------------------------------------------------------
create or replace function public.admin_royalty_terms(p_agreement uuid, p jsonb)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_me uuid := private.royalty_admin(); a public.licence_agreements; v_month date; d jsonb; v_id uuid; n numeric := 0;
begin
  select * into a from public.licence_agreements where id = p_agreement;
  if a.id is null or a.financial_model = 'none' then raise exception 'no paid agreement'; end if;
  v_month := coalesce(((p->>'from') || '-01')::date, date_trunc('month', a.starts_on)::date);
  if v_month <= (select max(month) from public.royalty_months) then raise exception 'month closed'; end if;
  for d in select x from jsonb_array_elements(coalesce(p->'deductions', '[]')) x loop
    if char_length(coalesce(d->>'label', '')) < 3 or (d->>'percent')::numeric not between 0.001 and 100 then raise exception 'check the deductions'; end if; n := n + (d->>'percent')::numeric;
  end loop;
  if n > 100 then raise exception 'check the deductions'; end if;
  if (a.financial_model in ('revenue_pool', 'minimum_guarantee') and coalesce((p->>'master')::numeric, 0) + coalesce((p->>'performer')::numeric, 0) + coalesce((p->>'composition')::numeric, 0) not between 0.001 and 100)
    or (a.financial_model in ('fixed_annual_fee', 'minimum_guarantee') and p->>'annual' is null)
    or (a.financial_model = 'revenue_share' and p->>'income' is null) or (a.financial_model = 'per_usage' and p->>'per_play' is null)
    or (a.financial_model = 'society_fee' and p->>'annual' is null and p->>'per_play' is null)
    or (a.financial_model = 'society_fee' and p->>'annual' is not null and p->>'per_play' is not null) then raise exception 'terms incomplete'; end if;
  if a.financial_model = 'minimum_guarantee' and coalesce(p->>'guarantee_funding', '') = '' then raise exception 'say how the guarantee is funded'; end if;
  insert into public.royalty_terms (agreement_id, starts_month, currency, pool, master_percent, performer_percent, composition_percent, income_percent, annual_amount, per_play, per_download, guarantee_funding, count_offline, min_seconds, deductions, source, created_by)
    values (a.id, v_month, upper(p->>'currency'), coalesce(nullif(p->>'pool', ''), 'main'), (p->>'master')::numeric, (p->>'performer')::numeric, (p->>'composition')::numeric, (p->>'income')::numeric, (p->>'annual')::numeric, (p->>'per_play')::numeric,
      (p->>'per_download')::numeric, nullif(p->>'guarantee_funding', ''), coalesce((p->>'count_offline')::boolean, true), coalesce((p->>'min_seconds')::int, 30), coalesce(p->'deductions', '[]'), p->>'source', v_me)
    on conflict (agreement_id, starts_month) do update set currency = excluded.currency, pool = excluded.pool, master_percent = excluded.master_percent, performer_percent = excluded.performer_percent, composition_percent = excluded.composition_percent,
      income_percent = excluded.income_percent, annual_amount = excluded.annual_amount, per_play = excluded.per_play, per_download = excluded.per_download, guarantee_funding = excluded.guarantee_funding, count_offline = excluded.count_offline,
      min_seconds = excluded.min_seconds, deductions = excluded.deductions, source = excluded.source, created_by = excluded.created_by, created_at = now() returning id into v_id;
  perform private.royalty_log('royalty.terms', 'royalty_terms', v_id, p || jsonb_build_object('agreement', a.reference, 'month', v_month));
end;
$$;

create or replace function public.admin_royalty_payee(p_holder uuid, p jsonb)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_cur text := upper(p->>'currency');
begin
  perform private.royalty_admin();
  if (select kind from public.rights_holders where id = p_holder) is not distinct from 'public_domain' then raise exception 'nobody to pay'; end if;
  if exists (select 1 from public.royalty_line_items where rights_holder_id = p_holder and currency <> v_cur) then raise exception 'currency is fixed once money is recorded'; end if;
  insert into public.royalty_payees (rights_holder_id, currency, min_payout, withholding_percent, withholding_note)
    values (p_holder, v_cur, coalesce((p->>'min_payout')::numeric, 0), coalesce((p->>'withholding')::numeric, 0), nullif(btrim(p->>'withholding_note'), ''))
    on conflict (rights_holder_id) do update set currency = excluded.currency, min_payout = excluded.min_payout, withholding_percent = excluded.withholding_percent, withholding_note = excluded.withholding_note, updated_at = now();
  perform private.royalty_log('royalty.payee', 'rights_holders', p_holder, p);
end;
$$;

create or replace function public.admin_royalty_input(p_kind text, p jsonb)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_me uuid := private.royalty_admin(); v_month date := ((p->>'month') || '-01')::date;
begin
  if v_month <= (select max(month) from public.royalty_months) then raise exception 'month closed'; end if;
  if p_kind = 'pool' then
    insert into public.royalty_pools (month, pool, currency, amount, funding, created_by) values (v_month, coalesce(nullif(p->>'pool', ''), 'main'), upper(p->>'currency'), (p->>'amount')::numeric, btrim(p->>'source'), v_me)
      on conflict (month, pool) do update set currency = excluded.currency, amount = excluded.amount, funding = excluded.funding, created_by = excluded.created_by, created_at = now();
  elsif p_kind = 'income' then
    insert into public.royalty_income (agreement_id, month, amount, source, created_by) values ((p->>'agreement')::uuid, v_month, (p->>'amount')::numeric, btrim(p->>'source'), v_me)
      on conflict (agreement_id, month) do update set amount = excluded.amount, source = excluded.source, created_by = excluded.created_by, created_at = now();
  elsif p_kind = 'rate' then
    if (p->>'day')::date <= (select (max(month) + interval '1 month - 1 day')::date from public.royalty_months) then raise exception 'month closed'; end if;
    insert into public.exchange_rates (from_currency, to_currency, day, rate, source, created_by) values (upper(p->>'from'), upper(p->>'to'), (p->>'day')::date, (p->>'rate')::numeric, btrim(p->>'source'), v_me)
      on conflict (from_currency, to_currency, day) do update set rate = excluded.rate, source = excluded.source, created_by = excluded.created_by, created_at = now();
  else raise exception 'unknown'; end if;
  perform private.royalty_log('royalty.' || p_kind, 'royalty_' || p_kind, null, p);
end;
$$;

create or replace function public.admin_royalty_month(p_month date)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare v_end date := (p_month + interval '1 month - 1 day')::date; v_closed boolean := exists (select 1 from public.royalty_months where month = p_month);
begin
  perform private.royalty_admin();
  return jsonb_build_object('month', to_char(p_month, 'YYYY-MM'), 'closed', v_closed, 'problems', case when v_closed then '[]' else private.royalty_problems(p_month) end,
    'plays', case when v_closed then (select plays from public.royalty_months where month = p_month) else
      (select count(*) from public.stream_events where qualified and counted_month is null and started_at < p_month + interval '1 month') + (select count(*) from public.offline_plays where valid and counted_month is null and started_at < p_month + interval '1 month') end,
    'refused', coalesce((select jsonb_object_agg(coalesce(reason, 'other'), n) from (select reason, count(*) n from (select reason, started_at from public.stream_events where not qualified union all select reason, started_at from public.offline_plays where not valid) x
      where started_at >= p_month and started_at < p_month + interval '1 month' group by 1) y), '{}'),
    'pools', coalesce((select jsonb_agg(jsonb_build_object('pool', pool, 'amount', amount, 'currency', currency, 'source', funding)) from public.royalty_pools where month = p_month), '[]'),
    'lines', coalesce(case when v_closed then
      (select jsonb_agg(jsonb_build_object('kind', l.kind, 'who', h.legal_name, 'song', r.title, 'right', l.right_type, 'plays', l.plays, 'of', l.pool_plays, 'percent', l.percent, 'amount', l.amount, 'currency', l.currency, 'note', l.note) order by h.legal_name, r.title, l.kind)
        from public.royalty_line_items l join public.rights_holders h on h.id = l.rights_holder_id left join public.recordings r on r.id = l.recording_id where l.month = p_month)
    else (select jsonb_agg(jsonb_build_object('kind', l.kind, 'who', h.legal_name, 'song', r.title, 'right', l.right_type, 'plays', l.plays, 'of', l.pool_plays, 'percent', l.percent, 'note', l.note,
          'amount', trunc(l.source_amount * coalesce(private.exchange(l.source_currency, p.currency, v_end), 1), 6), 'currency', case when private.exchange(l.source_currency, p.currency, v_end) is null then l.source_currency else p.currency end) order by h.legal_name, r.title, l.kind)
        from private.royalty_lines(p_month) l join public.rights_holders h on h.id = l.holder left join public.recordings r on r.id = l.recording_id left join public.royalty_payees p on p.rights_holder_id = l.holder) end, '[]'));
end;
$$;

create or replace function public.admin_royalty_close(p_month date)
returns integer language plpgsql security definer set search_path = ''
as $$
declare v_me uuid := private.royalty_admin(); v_end date := (p_month + interval '1 month - 1 day')::date; n integer; v_plays integer := 0; k integer;
begin
  -- Nothing may arrive or change halfway through.
  lock table public.stream_events, public.offline_plays, public.download_uses, public.royalty_months, public.royalty_pools, public.royalty_terms, public.royalty_income, public.exchange_rates, public.royalty_payees in share row exclusive mode;
  if jsonb_array_length(private.royalty_problems(p_month)) > 0 then raise exception 'month not ready'; end if;
  insert into public.royalty_line_items (month, kind, rights_holder_id, agreement_id, track_right_id, recording_id, right_type, plays, pool_plays, percent, source_amount, source_currency, rate, amount, currency, note, created_by)
    select p_month, l.kind, l.holder, l.agreement_id, l.track_right_id, l.recording_id, l.right_type, l.plays, l.pool_plays, l.percent, l.source_amount, l.source_currency, private.exchange(l.source_currency, p.currency, v_end),
      trunc(l.source_amount * private.exchange(l.source_currency, p.currency, v_end), 6), p.currency, l.note, v_me from private.royalty_lines(p_month) l join public.royalty_payees p on p.rights_holder_id = l.holder;
  get diagnostics n = row_count;
  update public.stream_events set counted_month = p_month where qualified and counted_month is null and started_at < p_month + interval '1 month'; get diagnostics k = row_count; v_plays := v_plays + k;
  update public.offline_plays set counted_month = p_month where valid and counted_month is null and started_at < p_month + interval '1 month'; get diagnostics k = row_count; v_plays := v_plays + k;
  update public.download_uses set counted_month = p_month where counted_month is null and at < p_month + interval '1 month';
  insert into public.royalty_months (month, plays, closed_by) values (p_month, v_plays, v_me);
  perform private.royalty_log('royalty.month_closed', 'royalty_months', null, jsonb_build_object('month', p_month, 'lines', n, 'plays', v_plays));
  return n;
end;
$$;

create or replace function public.admin_royalty_correct(p_holder uuid, p_amount numeric, p_why text, p_line uuid default null)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_me uuid := private.royalty_admin(); v_cur char(3); v_id uuid;
begin
  select currency into v_cur from public.royalty_payees where rights_holder_id = p_holder;
  if v_cur is null then raise exception 'set up the payee first'; end if;
  if coalesce(p_amount, 0) = 0 or char_length(btrim(coalesce(p_why, ''))) < 5 then raise exception 'say why'; end if;
  if p_line is not null and not exists (select 1 from public.royalty_line_items where id = p_line and rights_holder_id = p_holder) then raise exception 'not their record'; end if;
  insert into public.royalty_line_items (month, kind, rights_holder_id, source_amount, source_currency, rate, amount, currency, note, corrects, created_by)
    values (greatest(date_trunc('month', now() at time zone 'UTC')::date, (select (max(quarter) + interval '3 months')::date from public.royalty_statements where rights_holder_id = p_holder)), 'correction', p_holder, p_amount, v_cur, 1, p_amount, v_cur, btrim(p_why), p_line, v_me) returning id into v_id;
  perform private.royalty_log('royalty.corrected', 'royalty_line_items', v_id, jsonb_build_object('amount', p_amount, 'why', p_why));
end;
$$;

-- One statement for each person for each quarter. Whatever is not paid is carried to the next one.
create or replace function public.admin_royalty_statements(p_quarter date)
returns integer language plpgsql security definer set search_path = ''
as $$
declare v_me uuid := private.royalty_admin(); v_last date := (p_quarter + interval '2 months')::date; v_end date := (p_quarter + interval '3 months - 1 day')::date; h record; o numeric; e numeric; d numeric; c numeric; pd numeric; v_id uuid; n integer := 0;
begin
  lock table public.royalty_statements, public.royalty_line_items, public.royalty_payments in share row exclusive mode;
  if not exists (select 1 from public.royalty_months where month = v_last) then raise exception 'close every month of the quarter first'; end if;
  if exists (select 1 from public.royalty_statements where quarter > p_quarter) then raise exception 'later statements exist'; end if;
  for h in select p.* from public.royalty_payees p where not exists (select 1 from public.royalty_statements s where s.rights_holder_id = p.rights_holder_id and s.quarter = p_quarter) order by p.rights_holder_id loop
    select closing into o from public.royalty_statements where rights_holder_id = h.rights_holder_id order by quarter desc limit 1; o := coalesce(o, 0);
    select coalesce(sum(amount) filter (where kind not in ('deduction', 'correction')), 0), coalesce(sum(amount) filter (where kind = 'deduction'), 0), coalesce(sum(amount) filter (where kind = 'correction'), 0) into e, d, c
      from public.royalty_line_items where rights_holder_id = h.rights_holder_id and statement_id is null and month <= v_last;
    select coalesce(sum(gross), 0) into pd from public.royalty_payments where rights_holder_id = h.rights_holder_id and statement_id is null and paid_on <= v_end;
    if o = 0 and e = 0 and d = 0 and c = 0 and pd = 0 then continue; end if;
    n := n + 1;
    insert into public.royalty_statements (number, rights_holder_id, quarter, currency, opening, earned, deducted, corrected, paid, closing, issued_by)
      values ('BRK-' || to_char(p_quarter, 'YYYY"Q"Q') || '-' || lpad((select count(*) + 1 from public.royalty_statements where quarter = p_quarter)::text, 4, '0'), h.rights_holder_id, p_quarter, h.currency, o, e, d, c, pd, o + e + d + c - pd, v_me) returning id into v_id;
    update public.royalty_line_items set statement_id = v_id where rights_holder_id = h.rights_holder_id and statement_id is null and month <= v_last;
    update public.royalty_payments set statement_id = v_id where rights_holder_id = h.rights_holder_id and statement_id is null and paid_on <= v_end;
  end loop;
  perform private.royalty_log('royalty.statements', 'royalty_statements', null, jsonb_build_object('quarter', p_quarter, 'count', n));
  return n;
end;
$$;

-- Records a payment that has already been made elsewhere. Barak never moves money itself.
create or replace function public.admin_royalty_pay(p_holder uuid, p jsonb)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_me uuid := private.royalty_admin(); y public.royalty_payees; b record; v_gross numeric := (p->>'amount')::numeric; v_tax numeric; v_on date := (p->>'paid_on')::date; v_id uuid;
begin
  select * into y from public.royalty_payees where rights_holder_id = p_holder for update;
  if y.rights_holder_id is null then raise exception 'set up the payee first'; end if;
  select * into b from private.royalty_balance(p_holder);
  if v_gross is null or v_gross <= 0 or v_gross <> round(v_gross, 2) then raise exception 'check the amount'; end if;
  if v_gross > b.balance - b.held then raise exception 'more than is owed'; end if;
  if v_gross < y.min_payout then raise exception 'below the minimum payout'; end if;
  if v_on is null or v_on > (now() at time zone 'UTC')::date + 1 or v_on <= (select (max(quarter) + interval '3 months - 1 day')::date from public.royalty_statements where rights_holder_id = p_holder) then raise exception 'check the date'; end if;
  v_tax := round(v_gross * y.withholding_percent / 100, 2);
  insert into public.royalty_payments (rights_holder_id, paid_on, currency, gross, withheld, net, method, reference, note, created_by)
    values (p_holder, v_on, y.currency, v_gross, v_tax, v_gross - v_tax, btrim(p->>'method'), btrim(p->>'reference'), case when v_tax > 0 then y.withholding_note end, v_me) returning id into v_id;
  perform private.royalty_log('royalty.paid', 'royalty_payments', v_id, p);
end;
$$;
create or replace function public.admin_royalty_unpay(p_payment uuid, p_why text)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_me uuid := private.royalty_admin(); x public.royalty_payments; v_id uuid;
begin
  select * into x from public.royalty_payments where id = p_payment and reverses is null;
  if x.id is null then raise exception 'no such payment'; end if;
  if char_length(btrim(coalesce(p_why, ''))) < 5 then raise exception 'say why'; end if;
  insert into public.royalty_payments (rights_holder_id, paid_on, currency, gross, withheld, net, method, reference, note, reverses, created_by)
    values (x.rights_holder_id, (now() at time zone 'UTC')::date, x.currency, -x.gross, -x.withheld, -x.net, x.method, x.reference, btrim(p_why), x.id, v_me) returning id into v_id;
  perform private.royalty_log('royalty.payment_reversed', 'royalty_payments', v_id, jsonb_build_object('why', p_why));
end;
$$;

create or replace function public.admin_royalties()
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare v_last date; v_first date;
begin
  perform private.royalty_admin();
  select max(month) into v_last from public.royalty_months;
  select date_trunc('month', least((select min(started_at) from public.stream_events where qualified), (select min(started_at) from public.offline_plays where valid), (select min(starts_on)::timestamp at time zone 'UTC' from public.licence_agreements where financial_model <> 'none' and status in ('verified', 'expired')), now()) at time zone 'UTC')::date into v_first;
  return jsonb_build_object('next', to_char(coalesce(v_last + interval '1 month', v_first), 'YYYY-MM'),
    'closed', coalesce((select jsonb_agg(jsonb_build_object('month', to_char(month, 'YYYY-MM'), 'plays', plays, 'at', closed_at) order by month desc) from public.royalty_months), '[]'),
    'open_plays', (select count(*) from public.stream_events where qualified and counted_month is null) + (select count(*) from public.offline_plays where valid and counted_month is null),
    'agreements', coalesce((select jsonb_agg(jsonb_build_object('id', a.id, 'reference', a.reference, 'who', h.legal_name, 'model', a.financial_model, 'summary', a.financial_terms->>'summary', 'starts', a.starts_on, 'ends', a.ends_on, 'status', a.status,
        'terms', (select to_jsonb(t) from public.royalty_terms t where t.agreement_id = a.id order by t.starts_month desc limit 1)) order by a.created_at desc)
      from public.licence_agreements a join public.rights_holders h on h.id = a.licensor_id where a.financial_model <> 'none' and a.status in ('verified', 'expired', 'terminated')), '[]'),
    'payees', coalesce((select jsonb_agg(jsonb_build_object('id', h.id, 'name', h.legal_name, 'set', to_jsonb(p), 'balance', b.balance, 'held', b.held) order by h.legal_name)
      from public.rights_holders h left join public.royalty_payees p on p.rights_holder_id = h.id cross join lateral private.royalty_balance(h.id) b
      where p.rights_holder_id is not null or exists (select 1 from public.licence_agreements a where a.licensor_id = h.id and a.financial_model <> 'none' and a.status in ('verified', 'expired', 'terminated'))), '[]'),
    'statements', coalesce((select jsonb_agg(x.o) from (select jsonb_build_object('id', s.id, 'number', s.number, 'who', h.legal_name, 'quarter', to_char(s.quarter, 'YYYY"-Q"Q'), 'closing', s.closing, 'currency', s.currency) o
      from public.royalty_statements s join public.rights_holders h on h.id = s.rights_holder_id order by s.quarter desc, s.number limit 200) x), '[]'),
    'payments', coalesce((select jsonb_agg(x.o) from (select jsonb_build_object('id', y.id, 'who', h.legal_name, 'on', y.paid_on, 'gross', y.gross, 'withheld', y.withheld, 'net', y.net, 'currency', y.currency, 'method', y.method, 'reference', y.reference, 'note', y.note, 'reversal', y.reverses is not null,
        'reversed', exists (select 1 from public.royalty_payments z where z.reverses = y.id)) o from public.royalty_payments y join public.rights_holders h on h.id = y.rights_holder_id order by y.paid_on desc, y.created_at desc limit 200) x), '[]'));
end;
$$;

-- ---------------------------------------------------------------------------
-- 6. What an artist, label or distributor can see: their own, and nothing else
-- ---------------------------------------------------------------------------
create or replace function private.is_my_holder(p_holder uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select auth.uid() is not null and exists (select 1 from public.rights_holders h where h.id = p_holder and (
    exists (select 1 from public.artists a where a.id = h.artist_id and auth.uid() in (a.owner_profile_id, a.manager_profile_id))
    or exists (select 1 from public.labels l where l.id = h.label_id and l.owner_profile_id = auth.uid())
    or exists (select 1 from public.distributors d where d.id = h.distributor_id and d.owner_profile_id = auth.uid())));
$$;

create or replace function public.portal_royalties()
returns jsonb language sql stable security definer set search_path = ''
as $$
  select jsonb_build_object(
    'plays', coalesce((select jsonb_agg(jsonb_build_object('month', to_char(x.m, 'YYYY-MM'), 'song', x.title, 'artist', x.stage_name, 'online', x.online, 'offline', x.offline) order by x.m desc, x.online + x.offline desc, x.title) from (
      select date_trunc('month', e.at_ at time zone 'UTC') m, s.title, a.stage_name, count(*) filter (where not e.off) online, count(*) filter (where e.off) offline
        from (select song_id, started_at at_, false off from public.stream_events where qualified union all select song_id, started_at, true from public.offline_plays where valid) e
        join public.songs s on s.id = e.song_id join public.artists a on a.id = s.primary_artist_id
       where private.owns_song(s.id) and e.at_ > now() - interval '13 months' group by 1, s.id, 2, 3) x), '[]'),
    'accounts', coalesce((select jsonb_agg(jsonb_build_object('name', h.legal_name, 'currency', p.currency, 'min_payout', p.min_payout, 'balance', b.balance, 'held', b.held)) from public.rights_holders h
      join public.royalty_payees p on p.rights_holder_id = h.id cross join lateral private.royalty_balance(h.id) b where private.is_my_holder(h.id)), '[]'),
    'statements', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'number', s.number, 'who', h.legal_name, 'quarter', to_char(s.quarter, 'YYYY"-Q"Q'), 'closing', s.closing, 'currency', s.currency) order by s.quarter desc)
      from public.royalty_statements s join public.rights_holders h on h.id = s.rights_holder_id where private.is_my_holder(h.id)), '[]'),
    'payments', coalesce((select jsonb_agg(jsonb_build_object('on', y.paid_on, 'gross', y.gross, 'withheld', y.withheld, 'net', y.net, 'currency', y.currency, 'method', y.method, 'reference', y.reference, 'note', y.note, 'reversal', y.reverses is not null) order by y.paid_on desc)
      from public.royalty_payments y where private.is_my_holder(y.rights_holder_id)), '[]'))
  where auth.uid() is not null;
$$;

create or replace function public.royalty_statement(p_id uuid)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare s public.royalty_statements;
begin
  select * into s from public.royalty_statements where id = p_id;
  if s.id is null or not (private.is_my_holder(s.rights_holder_id) or (auth.uid() is not null and private.is_rights_admin())) then raise exception 'not found'; end if;
  return to_jsonb(s) - 'issued_by' || jsonb_build_object('who', (select legal_name from public.rights_holders where id = s.rights_holder_id), 'quarter', to_char(s.quarter, 'YYYY"-Q"Q'),
    'lines', coalesce((select jsonb_agg(jsonb_build_object('month', to_char(l.month, 'YYYY-MM'), 'kind', l.kind, 'song', r.title, 'right', l.right_type, 'plays', l.plays, 'of', l.pool_plays, 'percent', l.percent, 'amount', l.amount, 'note', l.note,
        'from', case when l.source_currency <> l.currency then jsonb_build_object('amount', l.source_amount, 'currency', l.source_currency, 'rate', l.rate) end) order by l.month, r.title, l.kind)
      from public.royalty_line_items l left join public.recordings r on r.id = l.recording_id where l.statement_id = s.id), '[]'),
    'payments', coalesce((select jsonb_agg(jsonb_build_object('on', y.paid_on, 'gross', y.gross, 'withheld', y.withheld, 'net', y.net, 'method', y.method, 'reference', y.reference, 'note', y.note) order by y.paid_on) from public.royalty_payments y where y.statement_id = s.id), '[]'));
end;
$$;

revoke all on all functions in schema private from public, anon;
do $$
declare f text;
begin
  for f in select p.oid::regprocedure::text from pg_proc p where p.pronamespace = 'public'::regnamespace and (p.proname like 'admin\_royalt%' or p.proname in ('portal_royalties', 'royalty_statement', 'record_stream')) loop
    execute 'revoke all on function ' || f || ' from public, anon, authenticated';
    execute 'grant execute on function ' || f || ' to service_role' || case when f like '%record_stream%' then '' else ', authenticated' end;
  end loop;
end
$$;
