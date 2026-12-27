-- GOSPEL WORLD · M1 · Reference data
-- Countries, languages and genres. Nothing here restricts access by geography.

create extension if not exists pg_trgm with schema extensions;

-- ---------------------------------------------------------------------------
-- Countries (ISO 3166-1 alpha-2). Priority markets are flagged for planning
-- only; they are never used as access restrictions.
-- ---------------------------------------------------------------------------
create table public.countries (
  iso_alpha2      char(2) primary key check (iso_alpha2 ~ '^[A-Z]{2}$'),
  name            text not null,
  region          text,
  is_priority_market boolean not null default false,
  created_at      timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- Languages (ISO 639-3). Any valid tag may be used for music metadata.
-- ---------------------------------------------------------------------------
create table public.languages (
  iso_639_3    char(3) primary key check (iso_639_3 ~ '^[a-z]{3}$'),
  name         text not null,
  native_name  text,
  script       text,
  created_at   timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- Genres: a curated hierarchy of Gospel traditions and styles.
-- names is keyed by BCP-47 language tag, e.g. {"en": "...", "pt": "..."}.
-- ---------------------------------------------------------------------------
create table public.genres (
  id          uuid primary key default gen_random_uuid(),
  slug        text not null unique check (slug ~ '^[a-z0-9-]+$'),
  parent_id   uuid references public.genres(id) on delete restrict,
  names       jsonb not null check (jsonb_typeof(names) = 'object' and names <> '{}'::jsonb),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
create index genres_parent_id_idx on public.genres (parent_id);

-- Shared updated_at maintenance
create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create trigger genres_set_updated_at
  before update on public.genres
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Seed data (reference only; no music)
-- ---------------------------------------------------------------------------
insert into public.countries (iso_alpha2, name, region, is_priority_market) values
  ('MZ', 'Mozambique',   'Southern Africa', true),
  ('ZW', 'Zimbabwe',     'Southern Africa', true),
  ('NG', 'Nigeria',      'Western Africa',  true),
  ('ZA', 'South Africa', 'Southern Africa', true),
  ('GH', 'Ghana',        'Western Africa',  true),
  ('US', 'United States', 'Americas',       false),
  ('GB', 'United Kingdom', 'Europe',        false),
  ('KR', 'South Korea',  'Asia',            false),
  ('BR', 'Brazil',       'Americas',        false)
on conflict (iso_alpha2) do nothing;

insert into public.languages (iso_639_3, name, native_name, script) values
  ('eng', 'English',    'English',    'Latin'),
  ('por', 'Portuguese', 'Português',  'Latin'),
  ('sna', 'Shona',      'chiShona',   'Latin'),
  ('yor', 'Yoruba',     'Èdè Yorùbá', 'Latin'),
  ('zul', 'Zulu',       'isiZulu',    'Latin'),
  ('twi', 'Twi',        'Twi',        'Latin'),
  ('fra', 'French',     'Français',   'Latin'),
  ('spa', 'Spanish',    'Español',    'Latin'),
  ('kor', 'Korean',     '한국어',       'Hangul')
on conflict (iso_639_3) do nothing;

insert into public.genres (slug, parent_id, names) values
  ('gospel', null, '{"en": "Gospel", "pt": "Gospel"}'),
  ('worship-praise', (select id from public.genres where slug = 'gospel'),
     '{"en": "Worship & Praise", "pt": "Louvor e Adoração"}'),
  ('hymns', (select id from public.genres where slug = 'gospel'),
     '{"en": "Hymns", "pt": "Hinos"}'),
  ('gospel-highlife', (select id from public.genres where slug = 'gospel'),
     '{"en": "Gospel Highlife", "pt": "Gospel Highlife"}'),
  ('gospel-afrobeats', (select id from public.genres where slug = 'gospel'),
     '{"en": "Gospel Afrobeats", "pt": "Gospel Afrobeats"}'),
  ('gospel-hip-hop', (select id from public.genres where slug = 'gospel'),
     '{"en": "Gospel Hip-Hop", "pt": "Gospel Hip-Hop"}'),
  ('southern-gospel', (select id from public.genres where slug = 'gospel'),
     '{"en": "Southern Gospel", "pt": "Southern Gospel"}'),
  ('choral', (select id from public.genres where slug = 'gospel'),
     '{"en": "Choral", "pt": "Coral"}'),
  ('contemporary-christian', (select id from public.genres where slug = 'gospel'),
     '{"en": "Contemporary Christian", "pt": "Cristão Contemporâneo"}')
on conflict (slug) do nothing;
