-- BARAK · Rights Phase 4 · Artist and label portals, review queue
--
-- Uploading is never approval. A song goes: draft, submitted, then a rights admin
-- approves it, asks for changes or rejects it. Approval writes the rights registry
-- (0011) from what was declared, and publishing still has to pass the licence engine.

-- ---------------------------------------------------------------------------
-- Territories: every ISO country, so nobody is limited to the launch markets
-- ---------------------------------------------------------------------------
insert into public.countries (iso_alpha2, name) values
('AD','Andorra'),('AE','United Arab Emirates'),('AF','Afghanistan'),('AG','Antigua & Barbuda'),('AI','Anguilla'),('AL','Albania'),('AM','Armenia'),('AO','Angola'),('AQ','Antarctica'),('AR','Argentina'),('AS','American Samoa'),('AT','Austria'),('AU','Australia'),('AW','Aruba'),('AX','Åland Islands'),('AZ','Azerbaijan'),('BA','Bosnia & Herzegovina'),('BB','Barbados'),('BD','Bangladesh'),('BE','Belgium'),('BF','Burkina Faso'),('BG','Bulgaria'),('BH','Bahrain'),('BI','Burundi'),('BJ','Benin'),('BL','St. Barthélemy'),('BM','Bermuda'),('BN','Brunei'),('BO','Bolivia'),('BQ','Caribbean Netherlands'),('BR','Brazil'),('BS','Bahamas'),('BT','Bhutan'),('BV','Bouvet Island'),('BW','Botswana'),('BY','Belarus'),('BZ','Belize'),('CA','Canada'),('CC','Cocos (Keeling) Islands'),('CD','Congo - Kinshasa'),('CF','Central African Republic'),('CG','Congo - Brazzaville'),('CH','Switzerland'),('CI','Côte d’Ivoire'),('CK','Cook Islands'),('CL','Chile'),('CM','Cameroon'),('CN','China'),('CO','Colombia'),('CR','Costa Rica'),('CU','Cuba'),('CV','Cape Verde'),('CW','Curaçao'),('CX','Christmas Island'),('CY','Cyprus'),('CZ','Czechia'),('DE','Germany'),('DJ','Djibouti'),('DK','Denmark'),('DM','Dominica'),('DO','Dominican Republic'),('DZ','Algeria'),('EC','Ecuador'),('EE','Estonia'),('EG','Egypt'),('EH','Western Sahara'),('ER','Eritrea'),('ES','Spain'),('ET','Ethiopia'),('FI','Finland'),('FJ','Fiji'),('FK','Falkland Islands'),('FM','Micronesia'),('FO','Faroe Islands'),('FR','France'),('GA','Gabon'),('GB','United Kingdom'),('GD','Grenada'),('GE','Georgia'),('GF','French Guiana'),('GG','Guernsey'),('GH','Ghana'),('GI','Gibraltar'),('GL','Greenland'),('GM','Gambia'),('GN','Guinea'),('GP','Guadeloupe'),('GQ','Equatorial Guinea'),('GR','Greece'),('GS','South Georgia & South Sandwich Islands'),('GT','Guatemala'),('GU','Guam'),('GW','Guinea-Bissau'),('GY','Guyana'),('HK','Hong Kong SAR China'),('HM','Heard & McDonald Islands'),('HN','Honduras'),('HR','Croatia'),('HT','Haiti'),('HU','Hungary'),('ID','Indonesia'),('IE','Ireland'),('IL','Israel'),('IM','Isle of Man'),('IN','India'),('IO','British Indian Ocean Territory'),('IQ','Iraq'),('IR','Iran'),('IS','Iceland'),('IT','Italy'),('JE','Jersey'),('JM','Jamaica'),('JO','Jordan'),('JP','Japan'),('KE','Kenya'),('KG','Kyrgyzstan'),('KH','Cambodia'),('KI','Kiribati'),('KM','Comoros'),('KN','St. Kitts & Nevis'),('KP','North Korea'),('KR','South Korea'),('KW','Kuwait'),('KY','Cayman Islands'),('KZ','Kazakhstan'),('LA','Laos'),('LB','Lebanon'),('LC','St. Lucia'),('LI','Liechtenstein'),('LK','Sri Lanka'),('LR','Liberia'),('LS','Lesotho'),('LT','Lithuania'),('LU','Luxembourg'),('LV','Latvia'),('LY','Libya'),('MA','Morocco'),('MC','Monaco'),('MD','Moldova'),('ME','Montenegro'),('MF','St. Martin'),('MG','Madagascar'),('MH','Marshall Islands'),('MK','North Macedonia'),('ML','Mali'),('MM','Myanmar (Burma)'),('MN','Mongolia'),('MO','Macao SAR China'),('MP','Northern Mariana Islands'),('MQ','Martinique'),('MR','Mauritania'),('MS','Montserrat'),('MT','Malta'),('MU','Mauritius'),('MV','Maldives'),('MW','Malawi'),('MX','Mexico'),('MY','Malaysia'),('MZ','Mozambique'),('NA','Namibia'),('NC','New Caledonia'),('NE','Niger'),('NF','Norfolk Island'),('NG','Nigeria'),('NI','Nicaragua'),('NL','Netherlands'),('NO','Norway'),('NP','Nepal'),('NR','Nauru'),('NU','Niue'),('NZ','New Zealand'),('OM','Oman'),('PA','Panama'),('PE','Peru'),('PF','French Polynesia'),('PG','Papua New Guinea'),('PH','Philippines'),('PK','Pakistan'),('PL','Poland'),('PM','St. Pierre & Miquelon'),('PN','Pitcairn Islands'),('PR','Puerto Rico'),('PS','Palestinian Territories'),('PT','Portugal'),('PW','Palau'),('PY','Paraguay'),('QA','Qatar'),('RE','Réunion'),('RO','Romania'),('RS','Serbia'),('RU','Russia'),('RW','Rwanda'),('SA','Saudi Arabia'),('SB','Solomon Islands'),('SC','Seychelles'),('SD','Sudan'),('SE','Sweden'),('SG','Singapore'),('SH','St. Helena'),('SI','Slovenia'),('SJ','Svalbard & Jan Mayen'),('SK','Slovakia'),('SL','Sierra Leone'),('SM','San Marino'),('SN','Senegal'),('SO','Somalia'),('SR','Suriname'),('SS','South Sudan'),('ST','São Tomé & Príncipe'),('SV','El Salvador'),('SX','Sint Maarten'),('SY','Syria'),('SZ','Eswatini'),('TC','Turks & Caicos Islands'),('TD','Chad'),('TF','French Southern Territories'),('TG','Togo'),('TH','Thailand'),('TJ','Tajikistan'),('TK','Tokelau'),('TL','Timor-Leste'),('TM','Turkmenistan'),('TN','Tunisia'),('TO','Tonga'),('TR','Türkiye'),('TT','Trinidad & Tobago'),('TV','Tuvalu'),('TW','Taiwan'),('TZ','Tanzania'),('UA','Ukraine'),('UG','Uganda'),('UM','U.S. Outlying Islands'),('US','United States'),('UY','Uruguay'),('UZ','Uzbekistan'),('VA','Vatican City'),('VC','St. Vincent & Grenadines'),('VE','Venezuela'),('VG','British Virgin Islands'),('VI','U.S. Virgin Islands'),('VN','Vietnam'),('VU','Vanuatu'),('WF','Wallis & Futuna'),('WS','Samoa'),('YE','Yemen'),('YT','Mayotte'),('ZA','South Africa'),('ZM','Zambia'),('ZW','Zimbabwe')
on conflict (iso_alpha2) do nothing;
insert into public.languages (iso_639_3, name, native_name, script) values
  ('nde','Northern Ndebele','isiNdebele','Latin'),('xho','Xhosa','isiXhosa','Latin'),('sot','Southern Sotho','Sesotho','Latin'),
  ('tsn','Tswana','Setswana','Latin'),('tso','Tsonga / Changana','Xitsonga','Latin'),('ven','Venda','Tshivenda','Latin'),
  ('ssw','Swati','siSwati','Latin'),('nya','Chichewa / Nyanja','Chichewa','Latin'),('bem','Bemba','Ichibemba','Latin'),
  ('seh','Sena','Cisena','Latin'),('ndc','Ndau','Cindau','Latin'),('vmw','Makhuwa','Emakhuwa','Latin'),
  ('swa','Swahili','Kiswahili','Latin'),('hau','Hausa','Hausa','Latin'),('ibo','Igbo','Igbo','Latin'),
  ('lin','Lingala','Lingála','Latin'),('kin','Kinyarwanda','Ikinyarwanda','Latin'),('lug','Ganda','Luganda','Latin'),
  ('amh','Amharic','አማርኛ','Ethiopic'),('afr','Afrikaans','Afrikaans','Latin')
on conflict (iso_639_3) do nothing;

-- ---------------------------------------------------------------------------
-- Accounts
-- ---------------------------------------------------------------------------
-- A label or distributor manages the artists it represents. An artist who has
-- their own account is owned by that account.
alter table public.artists add column manager_profile_id uuid references public.profiles(id) on delete set null;
create index artists_manager_idx on public.artists (manager_profile_id);
create unique index labels_one_per_owner on public.labels (owner_profile_id) where owner_profile_id is not null;
create unique index distributors_one_per_owner on public.distributors (owner_profile_id) where owner_profile_id is not null;

create or replace function private.owns_artist(_artist_id uuid)
returns boolean language sql stable security definer set search_path = ''
as $$ select exists (select 1 from public.artists a where a.id = _artist_id and auth.uid() in (a.owner_profile_id, a.manager_profile_id)); $$;
create or replace function private.owns_song(_song_id uuid)
returns boolean language sql stable security definer set search_path = ''
as $$ select exists (select 1 from public.songs s join public.artists a on a.id = s.primary_artist_id
                     where s.id = _song_id and auth.uid() in (a.owner_profile_id, a.manager_profile_id)); $$;
create or replace function private.owns_album(_album_id uuid)
returns boolean language sql stable security definer set search_path = ''
as $$ select exists (select 1 from public.albums al join public.artists a on a.id = al.primary_artist_id
                     where al.id = _album_id and auth.uid() in (a.owner_profile_id, a.manager_profile_id)); $$;

create or replace function public.admin_prepare_account_deletion(p_user uuid)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  if exists (select 1 from public.artists where p_user in (owner_profile_id, manager_profile_id)) then
    raise exception 'this account owns an artist profile; transfer ownership before deleting the account';
  end if;
  insert into public.admin_audit_log (actor_id, action, entity, entity_id)
    values (p_user, 'account.deletion_started', 'profiles', p_user);
end;
$$;

-- People asking to join. Written only by the portal function, which limits how many one address can send.
create table public.join_requests (
  id            uuid primary key default gen_random_uuid(),
  kind          text not null check (kind in ('artist', 'label', 'distributor')),
  name          text not null check (char_length(name) between 1 and 120),
  contact_name  text not null check (char_length(contact_name) between 1 and 120),
  email         text not null check (email ~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' and char_length(email) <= 254),
  phone         text check (phone is null or phone ~ '^\+?[0-9 ()-]{6,24}$'),
  country_code  char(2) references public.countries(iso_alpha2),
  link          text check (link is null or (link ~ '^https?://' and char_length(link) <= 300)),
  message       text check (message is null or char_length(message) <= 2000),
  status        text not null default 'new' check (status in ('new', 'invited', 'declined')),
  sender_hash   text not null,
  created_at    timestamptz not null default now()
);
create index join_requests_status_idx on public.join_requests (status, created_at);
create index join_requests_sender_idx on public.join_requests (sender_hash, created_at);

-- One-time links. Only the hash is kept, so reading this table never opens an account.
create table public.portal_invites (
  id          uuid primary key default gen_random_uuid(),
  code_hash   text not null unique check (code_hash ~ '^[a-f0-9]{64}$'),
  kind        text not null check (kind in ('artist', 'label', 'distributor', 'password')),
  email       text not null check (email = lower(email)),
  name        text check (name is null or char_length(name) between 1 and 120),
  country_code char(2) references public.countries(iso_alpha2),
  user_id     uuid,
  request_id  uuid references public.join_requests(id) on delete set null,
  created_by  uuid,
  expires_at  timestamptz not null default now() + interval '7 days',
  used_at     timestamptz,
  created_at  timestamptz not null default now(),
  constraint invite_target check ((kind = 'password') = (user_id is not null)),
  constraint invite_name check (kind = 'password' or name is not null)
);
create index portal_invites_request_idx on public.portal_invites (request_id);

-- ---------------------------------------------------------------------------
-- What the submitter declared, and the papers behind it
-- ---------------------------------------------------------------------------
alter table public.submissions
  add column details jsonb not null default '{}'::jsonb check (jsonb_typeof(details) = 'object' and pg_column_size(details) < 40000),
  add column declared_name text check (declared_name is null or char_length(declared_name) between 3 and 160),
  add column declared_at timestamptz,
  add column declaration_version text;
create unique index submissions_one_per_song on public.submissions (song_id) where song_id is not null;
revoke insert on public.submissions from authenticated;

create table public.submission_documents (
  id             uuid primary key default gen_random_uuid(),
  submission_id  uuid not null references public.submissions(id) on delete cascade,
  kind           text not null check (kind in ('signed_agreement', 'master_permission', 'composition_permission', 'sample_permission', 'other')),
  file_name      text not null check (char_length(file_name) between 1 and 200),
  storage_key    text not null unique,
  mime           text not null check (mime in ('application/pdf', 'image/jpeg', 'image/png')),
  size_bytes     integer not null check (size_bytes between 1 and 10485760),
  sha256         text not null check (sha256 ~ '^[a-f0-9]{64}$'),
  uploaded_by    uuid not null,
  created_at     timestamptz not null default now()
);
create index submission_documents_submission_idx on public.submission_documents (submission_id);

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('rights-documents', 'rights-documents', false, 10485760, array['application/pdf', 'image/jpeg', 'image/png'])
on conflict (id) do nothing;

-- A declaration made in the portal is evidence too; it lives on the submission.
alter table public.rights_evidence
  add column submission_id uuid references public.submissions(id) on delete restrict,
  drop constraint evidence_points_somewhere,
  add constraint evidence_points_somewhere check (num_nonnulls(storage_key, source_url, submission_id) >= 1);
create index rights_evidence_submission_idx on public.rights_evidence (submission_id);

do $$
declare t text;
begin
  foreach t in array array['join_requests', 'portal_invites', 'submission_documents'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
    execute format('grant all on public.%I to service_role', t);
  end loop;
end
$$;
grant select on public.join_requests, public.submission_documents to authenticated;
create policy join_requests_admin_read on public.join_requests for select to authenticated using ((select private.is_rights_admin()));
create policy submission_documents_read on public.submission_documents for select to authenticated
  using ((select private.is_rights_admin()) or exists (select 1 from public.submissions s where s.id = submission_id and private.owns_artist(s.artist_id)));

-- ---------------------------------------------------------------------------
-- Portal: what a signed-in artist or label can do
-- ---------------------------------------------------------------------------
create or replace function private.is_portal_user()
returns boolean language sql stable security definer set search_path = ''
as $$ select auth.uid() is not null and private.has_role(auth.uid(), 'artist'); $$;

create or replace function private.text_of(p jsonb, k text, n integer)
returns text language sql immutable set search_path = ''
as $$ select nullif(left(btrim(p->>k), n), ''); $$;

create or replace function private.make_slug(p_name text)
returns text language sql volatile set search_path = ''
as $$ select left(coalesce(nullif(btrim(regexp_replace(lower(p_name), '[^a-z0-9]+', '-', 'g'), '-'), ''), 'x'), 60) || '-' || substr(gen_random_uuid()::text, 1, 6); $$;

-- Lists every reason a submission is not ready. Empty means ready. The page shows the same list.
create or replace function private.submission_gaps(p_id uuid)
returns text[] language plpgsql stable security definer set search_path = ''
as $$
declare
  s public.submissions; d jsonb; v_kind text; gaps text[] := '{}'; has text[]; total numeric; v_org boolean;
begin
  select * into s from public.submissions where id = p_id;
  d := s.details; v_kind := d->'song'->>'kind';
  select coalesce(array_agg(distinct kind), '{}') into has from public.submission_documents where submission_id = p_id;
  select a.owner_profile_id is null into v_org from public.artists a where a.id = s.artist_id;

  if not exists (select 1 from public.song_media m join storage.objects o on o.bucket_id = 'quarantine' and o.name = m.audio_quarantine_key where m.song_id = s.song_id) then gaps := gaps || 'audio'::text; end if;
  if private.text_of(d->'master', 'owner', 160) is null then gaps := gaps || 'master_owner'::text; end if;
  if (d->'master'->>'controlled') is distinct from 'true' and not 'master_permission' = any (has) then gaps := gaps || 'master_permission'::text; end if;
  if v_kind is null or v_kind not in ('own', 'shared', 'cover', 'traditional') then gaps := gaps || 'song_kind'::text;
  elsif v_kind = 'traditional' then
    if char_length(coalesce(d->'song'->>'note', '')) < 10 then gaps := gaps || 'song_note'::text; end if;
  else
    select sum((w->>'share')::numeric) into total from jsonb_array_elements(coalesce(d->'song'->'writers', '[]')) w;
    if total is distinct from 100 then gaps := gaps || 'writer_shares'::text; end if;
    if exists (select 1 from jsonb_array_elements(coalesce(d->'song'->'writers', '[]')) w where (w->>'controlled') is distinct from 'true')
       and not 'composition_permission' = any (has) then gaps := gaps || 'composition_permission'::text; end if;
  end if;
  if jsonb_array_length(coalesce(d->'performers', '[]')) = 0 then gaps := gaps || 'performers'::text; end if;
  if exists (select 1 from jsonb_array_elements(coalesce(d->'performers', '[]')) x where (x->>'agreed') is distinct from 'true') then gaps := gaps || 'performers_agreed'::text; end if;
  if (d->>'samples') = 'true' and not 'sample_permission' = any (has) then gaps := gaps || 'sample_permission'::text; end if;
  if (d->>'worldwide') is distinct from 'true' and jsonb_array_length(coalesce(d->'territories', '[]')) = 0 then gaps := gaps || 'territories'::text; end if;
  if coalesce(d->>'payment', '') not in ('free', 'royalty') then gaps := gaps || 'payment'::text; end if;
  if (v_org or d->>'payment' = 'royalty') and not 'signed_agreement' = any (has) then gaps := gaps || 'signed_agreement'::text; end if;
  return gaps;
end;
$$;

-- Creates or updates a draft. Values are cleaned here; the page is never trusted.
create or replace function public.portal_save_song(p jsonb, p_submission uuid default null)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare
  v_artist uuid; v_song uuid; v_sub uuid; v_album uuid; v_status text; d jsonb; w jsonb; x jsonb;
  v_title text := private.text_of(p, 'title', 200); v_alb text := private.text_of(p, 'album', 200);
  v_isrc text := upper(regexp_replace(coalesce(p->>'isrc', ''), '[^A-Za-z0-9]', '', 'g'));
  v_iswc text := upper(regexp_replace(coalesce(p->'song'->>'iswc', ''), '[^A-Za-z0-9]', '', 'g'));
  v_lang text := nullif(p->>'language', ''); writers jsonb := '[]'; people jsonb := '[]'; places jsonb; v_ends date;
begin
  if not private.is_portal_user() then raise exception 'artist account needed'; end if;
  if v_title is null then raise exception 'title'; end if;
  if v_isrc <> '' and v_isrc !~ '^[A-Z]{2}[A-Z0-9]{3}[0-9]{7}$' then raise exception 'isrc'; end if;
  if v_iswc <> '' and v_iswc !~ '^T[0-9]{10}$' then raise exception 'iswc'; end if;
  if v_lang is not null and not exists (select 1 from public.languages where iso_639_3 = v_lang) then raise exception 'language'; end if;
  if v_isrc <> '' and exists (select 1 from public.songs o where o.isrc = v_isrc
       and o.id is distinct from (select song_id from public.submissions where id = p_submission)) then raise exception 'isrc_used'; end if;

  if p_submission is null then
    v_artist := (p->>'artist_id')::uuid;
    if not private.owns_artist(v_artist) then raise exception 'not your artist'; end if;
    if exists (select 1 from public.artists where id = v_artist and status = 'suspended') then raise exception 'suspended'; end if;
    if (select count(*) from public.submissions where submitted_by = auth.uid() and status in ('draft', 'submitted', 'in_review', 'changes_requested')) >= 200 then
      raise exception 'too many open songs';
    end if;
  else
    select id, artist_id, song_id, status into v_sub, v_artist, v_song, v_status from public.submissions where id = p_submission for update;
    if v_sub is null or not private.owns_artist(v_artist) then raise exception 'not your song'; end if;
    if v_status not in ('draft', 'changes_requested') then raise exception 'already sent'; end if;
  end if;

  for w in select * from jsonb_array_elements(case jsonb_typeof(p->'song'->'writers') when 'array' then p->'song'->'writers' else '[]' end) limit 30 loop
    if private.text_of(w, 'name', 160) is null then continue; end if;
    if coalesce(w->>'share', '') !~ '^[0-9]{1,3}(\.[0-9]{1,3})?$' or (w->>'share')::numeric not between 0.001 and 100 then raise exception 'share'; end if;
    if coalesce(w->>'role', '') not in ('composer', 'lyricist', 'both', 'arranger', 'translator') then raise exception 'role'; end if;
    writers := writers || jsonb_build_object('name', private.text_of(w, 'name', 160), 'role', w->>'role', 'share', (w->>'share')::numeric,
      'publisher', private.text_of(w, 'publisher', 160), 'controlled', coalesce(w->>'controlled', '') = 'true');
  end loop;
  for x in select * from jsonb_array_elements(case jsonb_typeof(p->'performers') when 'array' then p->'performers' else '[]' end) limit 60 loop
    if private.text_of(x, 'name', 160) is null then continue; end if;
    if coalesce(x->>'role', '') not in ('performer', 'featured_performer', 'producer', 'conductor', 'accompanist') then raise exception 'role'; end if;
    people := people || jsonb_build_object('name', private.text_of(x, 'name', 160), 'role', x->>'role', 'agreed', coalesce(x->>'agreed', '') = 'true');
  end loop;
  select coalesce(jsonb_agg(c.iso_alpha2 order by c.iso_alpha2), '[]') into places from public.countries c
    where jsonb_typeof(p->'territories') = 'array' and p->'territories' ? c.iso_alpha2::text;
  if coalesce(p->>'ends_on', '') <> '' then
    v_ends := (p->>'ends_on')::date;
    if v_ends <= current_date then raise exception 'ends_on'; end if;
  end if;

  d := jsonb_build_object(
    'album', v_alb,
    'master', jsonb_build_object('owner', private.text_of(p->'master', 'owner', 160), 'controlled', coalesce(p->'master'->>'controlled', '') = 'true',
      'year', case when p->'master'->>'year' ~ '^(19|20)[0-9]{2}$' and (p->'master'->>'year')::int <= extract(year from now()) then (p->'master'->>'year')::int end,
      'country', (select iso_alpha2 from public.countries where iso_alpha2 = p->'master'->>'country')),
    'song', jsonb_build_object('kind', p->'song'->>'kind', 'title', private.text_of(p->'song', 'title', 200), 'iswc', nullif(v_iswc, ''),
      'note', private.text_of(p->'song', 'note', 2000), 'writers', writers),
    'performers', people,
    'samples', coalesce(p->>'samples', '') = 'true', 'samples_note', private.text_of(p, 'samples_note', 1000),
    'worldwide', coalesce(p->>'worldwide', '') = 'true', 'territories', places,
    'offline', coalesce(p->>'offline', '') = 'true', 'ends_on', v_ends,
    'payment', case when p->>'payment' in ('free', 'royalty') then p->>'payment' end, 'terms_note', private.text_of(p, 'terms_note', 2000));

  if v_alb is not null then
    select id into v_album from public.albums where primary_artist_id = v_artist and lower(title) = lower(v_alb) order by created_at limit 1;
    if v_album is null then
      insert into public.albums (primary_artist_id, slug, title) values (v_artist, private.make_slug(v_alb), v_alb) returning id into v_album;
    end if;
  end if;
  if v_song is null then
    insert into public.songs (primary_artist_id, title) values (v_artist, v_title) returning id into v_song;
    insert into public.submissions (artist_id, submitted_by, kind, song_id) values (v_artist, auth.uid(), 'song', v_song) returning id into v_sub;
  end if;
  update public.songs set title = v_title, album_id = v_album, isrc = nullif(v_isrc, ''), language_iso_639_3 = v_lang,
    track_no = case when p->>'track_no' ~ '^[1-9][0-9]{0,2}$' then (p->>'track_no')::int end,
    duration_ms = case when p->>'duration_ms' ~ '^[1-9][0-9]{3,7}$' then (p->>'duration_ms')::int else duration_ms end where id = v_song;
  delete from public.song_genres where song_id = v_song;
  insert into public.song_genres (song_id, genre_id) select v_song, id from public.genres where slug = p->>'genre';
  update public.submissions set details = d, declared_name = null, declared_at = null, declaration_version = null where id = v_sub;
  return v_sub;
end;
$$;

create or replace function public.portal_submit_song(p_submission uuid, p_name text, p_version text)
returns void language plpgsql security definer set search_path = ''
as $$
declare s public.submissions; gaps text[];
begin
  if not private.is_portal_user() then raise exception 'artist account needed'; end if;
  select * into s from public.submissions where id = p_submission for update;
  if s.id is null or not private.owns_artist(s.artist_id) then raise exception 'not your song'; end if;
  if s.status not in ('draft', 'changes_requested') then raise exception 'already sent'; end if;
  if char_length(btrim(coalesce(p_name, ''))) < 3 or coalesce(p_version, '') !~ '^[0-9]{4}-[0-9]{2}$' then raise exception 'declaration'; end if;
  gaps := private.submission_gaps(s.id);
  if cardinality(gaps) > 0 then raise exception 'gaps:%', array_to_string(gaps, ','); end if;
  update public.submissions set status = 'submitted', submitted_at = now(), declared_name = left(btrim(p_name), 160), declared_at = now(), declaration_version = p_version where id = s.id;
  update public.songs set status = 'submitted' where id = s.song_id;
  update public.artists set status = 'pending' where id = s.artist_id and status = 'draft';
  insert into public.submission_events (submission_id, actor_id, event) values (s.id, auth.uid(), 'submitted');
end;
$$;

-- The owner can take their song back at any time. It stops playing at once.
create or replace function public.portal_withdraw_song(p_submission uuid)
returns void language plpgsql security definer set search_path = ''
as $$
declare s public.submissions; v_song text;
begin
  select * into s from public.submissions where id = p_submission for update;
  if s.id is null or not private.owns_artist(s.artist_id) then raise exception 'not your song'; end if;
  if s.status in ('withdrawn') then return; end if;
  update public.submissions set status = 'withdrawn', decided_at = now() where id = s.id;
  select status into v_song from public.songs where id = s.song_id;
  update public.songs set status = 'withdrawn' where id = s.song_id;
  if v_song = 'published' then
    insert into public.takedown_actions (song_id, action, reason, actioned_by) values (s.song_id, 'takedown', 'withdrawn by the owner', auth.uid());
  end if;
  insert into public.submission_events (submission_id, actor_id, event) values (s.id, auth.uid(), 'withdrawn');
end;
$$;

create or replace function public.portal_save_artist(p jsonb, p_artist uuid default null)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare v_id uuid := p_artist; v_name text := private.text_of(p, 'name', 120); v_cc char(2); v_site text := private.text_of(p, 'website', 300);
begin
  if not private.is_portal_user() then raise exception 'artist account needed'; end if;
  if v_name is null then raise exception 'name'; end if;
  if v_site is not null and v_site !~ '^https://' then raise exception 'website'; end if;
  select iso_alpha2 into v_cc from public.countries where iso_alpha2 = p->>'country';
  if v_id is null then
    if not exists (select 1 from public.labels where owner_profile_id = auth.uid()) and not exists (select 1 from public.distributors where owner_profile_id = auth.uid()) then
      raise exception 'labels only';
    end if;
    if (select count(*) from public.artists where manager_profile_id = auth.uid()) >= 500 then raise exception 'too many artists'; end if;
    insert into public.artists (manager_profile_id, slug, stage_name, country_code) values (auth.uid(), private.make_slug(v_name), v_name, v_cc) returning id into v_id;
  else
    if not private.owns_artist(v_id) then raise exception 'not your artist'; end if;
    -- A name that listeners already see is changed by a rights admin, so nobody can take over another artist's name.
    if exists (select 1 from public.artists where id = v_id and status = 'verified' and stage_name <> v_name) then raise exception 'name_locked'; end if;
    update public.artists set stage_name = v_name, country_code = v_cc where id = v_id and status <> 'suspended';
  end if;
  insert into public.artist_profiles (artist_id, bio, website) values (v_id, jsonb_strip_nulls(jsonb_build_object('en', private.text_of(p, 'bio', 2000))), v_site)
    on conflict (artist_id) do update set bio = excluded.bio, website = excluded.website;
  return v_id;
end;
$$;

-- A correction or dispute. It never blocks a song by itself: a rights admin decides that.
create or replace function public.portal_report(p_song uuid, p_type text, p_text text)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_rec uuid; v_name text;
begin
  if not private.is_portal_user() then raise exception 'artist account needed'; end if;
  select recording_id into v_rec from public.songs where id = p_song and (status = 'published' or private.owns_song(id));
  if v_rec is null then raise exception 'song not found'; end if;
  if (select count(*) from public.copyright_claims where created_by = auth.uid() and created_at > now() - interval '1 day') >= 10 then raise exception 'too many reports today'; end if;
  select coalesce(display_name, 'Artist') into v_name from public.profiles where id = auth.uid();
  insert into public.copyright_claims (recording_id, claim_type, claimant_name, description, blocking, created_by)
    values (v_rec, p_type, v_name, left(btrim(p_text), 5000), false, auth.uid());
end;
$$;

-- Everything the portal page needs, for this person only.
create or replace function public.portal_me()
returns jsonb language sql stable security definer set search_path = ''
as $$
  select jsonb_build_object(
    'admin', private.has_role(auth.uid(), 'admin'), 'artist', private.has_role(auth.uid(), 'artist'),
    'name', (select display_name from public.profiles where id = auth.uid()),
    'org', coalesce((select jsonb_build_object('kind', 'label', 'name', name) from public.labels where owner_profile_id = auth.uid()),
                    (select jsonb_build_object('kind', 'distributor', 'name', name) from public.distributors where owner_profile_id = auth.uid())),
    'artists', coalesce((select jsonb_agg(jsonb_build_object('id', a.id, 'name', a.stage_name, 'country', a.country_code, 'status', a.status,
                           'website', ap.website, 'bio', ap.bio->>'en') order by a.stage_name)
                         from public.artists a left join public.artist_profiles ap on ap.artist_id = a.id
                         where auth.uid() in (a.owner_profile_id, a.manager_profile_id)), '[]'),
    'songs', coalesce((select jsonb_agg(x.o order by x.c desc) from (
        select s.created_at c, jsonb_build_object('id', s.id, 'song_id', so.id, 'artist_id', s.artist_id, 'title', so.title, 'status', s.status, 'song_status', so.status,
          'isrc', so.isrc, 'language', so.language_iso_639_3, 'track_no', so.track_no, 'duration_ms', so.duration_ms, 'note', s.reviewer_notes, 'details', s.details,
          'genre', (select g.slug from public.song_genres sg join public.genres g on g.id = sg.genre_id where sg.song_id = so.id limit 1),
          'gaps', case when s.status in ('draft', 'changes_requested') then to_jsonb(private.submission_gaps(s.id)) end,
          'audio', exists (select 1 from public.song_media m where m.song_id = so.id and m.audio_quarantine_key is not null),
          'documents', coalesce((select jsonb_agg(jsonb_build_object('id', dd.id, 'kind', dd.kind, 'name', dd.file_name) order by dd.created_at) from public.submission_documents dd where dd.submission_id = s.id), '[]')) o
        from public.submissions s join public.songs so on so.id = s.song_id where private.owns_artist(s.artist_id) order by s.created_at desc limit 500) x), '[]'))
  where auth.uid() is not null;
$$;

-- ---------------------------------------------------------------------------
-- Used by the portal function only (service role)
-- ---------------------------------------------------------------------------
create or replace function public.portal_finish_invite(p_invite uuid, p_user uuid)
returns void language plpgsql security definer set search_path = ''
as $$
declare i public.portal_invites;
begin
  select * into i from public.portal_invites where id = p_invite;
  update public.profiles set display_name = left(i.name, 80), country_code = i.country_code where id = p_user;
  insert into public.user_roles (user_id, role, granted_by) values (p_user, 'artist', i.created_by) on conflict do nothing;
  if i.kind = 'artist' then
    insert into public.artists (owner_profile_id, slug, stage_name, country_code) values (p_user, private.make_slug(i.name), i.name, i.country_code);
  elsif i.kind = 'label' then insert into public.labels (name, country_code, owner_profile_id) values (i.name, i.country_code, p_user);
  else insert into public.distributors (name, country_code, owner_profile_id) values (i.name, i.country_code, p_user); end if;
  insert into public.admin_audit_log (actor_id, action, entity, entity_id, after)
    values (p_user, 'portal.joined', 'portal_invites', i.id, jsonb_build_object('kind', i.kind, 'name', i.name));
end;
$$;

-- ---------------------------------------------------------------------------
-- Rights admins
-- ---------------------------------------------------------------------------
create or replace function public.admin_portal()
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
begin
  if not private.is_rights_admin() then raise exception 'rights admins only'; end if;
  return jsonb_build_object(
    'requests', coalesce((select jsonb_agg(to_jsonb(r) - 'sender_hash' order by r.created_at) from public.join_requests r where r.status = 'new'), '[]'),
    'songs', coalesce((select jsonb_agg(x.o order by x.c) from (
      select s.submitted_at c, jsonb_build_object('id', s.id, 'song_id', so.id, 'title', so.title, 'isrc', so.isrc, 'language', so.language_iso_639_3, 'duration_ms', so.duration_ms,
        'artist', a.stage_name, 'artist_status', a.status, 'country', a.country_code, 'submitted_at', s.submitted_at, 'declared_name', s.declared_name, 'details', s.details,
        'org', coalesce((select l.name from public.labels l where l.owner_profile_id = a.manager_profile_id), (select ds.name from public.distributors ds where ds.owner_profile_id = a.manager_profile_id)),
        'same_title', (select count(*) from public.songs o where o.id <> so.id and lower(o.title) = lower(so.title) and o.status = 'published'),
        'documents', coalesce((select jsonb_agg(jsonb_build_object('id', dd.id, 'kind', dd.kind, 'name', dd.file_name) order by dd.created_at) from public.submission_documents dd where dd.submission_id = s.id), '[]')) o
      from public.submissions s join public.songs so on so.id = s.song_id join public.artists a on a.id = s.artist_id
      where s.status in ('submitted', 'in_review') order by s.submitted_at limit 200) x), '[]'),
    'claims', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'type', c.claim_type, 'who', c.claimant_name, 'text', c.description, 'blocking', c.blocking, 'at', c.created_at, 'recording', r.title,
        'artist', (select a.stage_name from public.songs so join public.artists a on a.id = so.primary_artist_id where so.recording_id = r.id limit 1)) order by c.created_at)
      from public.copyright_claims c left join public.recordings r on r.id = c.recording_id where c.status in ('open', 'investigating', 'counter_notice')), '[]'),
    'people', coalesce((select jsonb_agg(jsonb_build_object('id', u.id, 'email', u.email, 'name', p.display_name) order by p.display_name) from auth.users u join public.profiles p on p.id = u.id
      where private.has_role(u.id, 'artist') and not private.has_role(u.id, 'admin')), '[]'),
    'live', (select count(*) from public.songs where status = 'published'));
end;
$$;

create or replace function public.admin_decline_request(p_id uuid)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  if not private.is_rights_admin() then raise exception 'rights admins only'; end if;
  update public.join_requests set status = 'declined' where id = p_id and status = 'new';
  insert into public.admin_audit_log (actor_id, action, entity, entity_id) values (auth.uid(), 'portal.request_declined', 'join_requests', p_id);
end;
$$;

create or replace function public.admin_create_invite(p_hash text, p_kind text, p_email text, p_name text, p_country text, p_request uuid default null, p_user uuid default null)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare v_id uuid; v_email text := lower(btrim(p_email));
begin
  if not private.is_rights_admin() or auth.uid() is null then raise exception 'rights admins only'; end if;
  if p_kind = 'password' then
    if private.has_role(p_user, 'admin') then raise exception 'not for admin accounts'; end if;
    select lower(email) into v_email from auth.users where id = p_user;
    if v_email is null then raise exception 'no such account'; end if;
  elsif exists (select 1 from auth.users where lower(email) = v_email) then raise exception 'account exists';
  end if;
  -- A new link always replaces the old ones for the same person.
  update public.portal_invites set expires_at = now() where email = v_email and used_at is null and expires_at > now();
  insert into public.portal_invites (code_hash, kind, email, name, country_code, request_id, user_id, created_by)
    values (p_hash, p_kind, v_email, case when p_kind <> 'password' then left(btrim(p_name), 120) end, nullif(p_country, ''), p_request, case when p_kind = 'password' then p_user end, auth.uid()) returning id into v_id;
  update public.join_requests set status = 'invited' where id = p_request;
  insert into public.admin_audit_log (actor_id, action, entity, entity_id, after) values (auth.uid(), 'portal.invited', 'portal_invites', v_id, jsonb_build_object('kind', p_kind, 'email', v_email));
  return v_id;
end;
$$;

create or replace function public.admin_return_song(p_submission uuid, p_decision text, p_note text)
returns void language plpgsql security definer set search_path = ''
as $$
declare s public.submissions;
begin
  if not private.is_rights_admin() then raise exception 'rights admins only'; end if;
  if p_decision not in ('changes_requested', 'rejected') then raise exception 'unknown decision'; end if;
  if char_length(btrim(coalesce(p_note, ''))) < 5 then raise exception 'say why'; end if;
  select * into s from public.submissions where id = p_submission and status in ('submitted', 'in_review') for update;
  if s.id is null then raise exception 'not waiting for review'; end if;
  update public.submissions set status = p_decision, reviewer_id = auth.uid(), reviewer_notes = left(btrim(p_note), 2000), decided_at = now() where id = s.id;
  update public.songs set status = p_decision where id = s.song_id;
  insert into public.submission_events (submission_id, actor_id, event, note) values (s.id, auth.uid(), p_decision, left(btrim(p_note), 2000));
  insert into public.admin_audit_log (actor_id, action, entity, entity_id, after) values (auth.uid(), 'submission.' || p_decision, 'submissions', s.id, jsonb_build_object('note', p_note));
end;
$$;

-- Approval. The admin confirms each check by name; the registry is written from the
-- declaration; then the licence engine decides whether it may be published.
create or replace function public.admin_approve_song(p_submission uuid, p_checks jsonb, p_terms jsonb default '{}')
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  s public.submissions; so public.songs; ar public.artists; d jsonb; gaps text[]; k text; w jsonb; x jsonb; n integer := 0;
  v_me uuid; v_owner uuid; v_who uuid; v_rec uuid; v_comp uuid; v_agr uuid; v_agr2 uuid; v_split uuid; v_doc public.submission_documents;
  v_ref text; v_type text; v_kind text; v_model text; v_mine numeric := 0; v_label public.labels; v_dist public.distributors; v_decl text;
begin
  if not private.is_rights_admin() or auth.uid() is null then raise exception 'rights admins only'; end if;
  foreach k in array array['listened', 'owner', 'writers', 'performers'] loop
    if (p_checks->>k) is distinct from 'true' then raise exception 'check not confirmed: %', k; end if;
  end loop;
  select * into s from public.submissions where id = p_submission and status in ('submitted', 'in_review') for update;
  if s.id is null then raise exception 'not waiting for review'; end if;
  gaps := private.submission_gaps(s.id);
  if cardinality(gaps) > 0 then raise exception 'gaps:%', array_to_string(gaps, ','); end if;
  select * into so from public.songs where id = s.song_id; select * into ar from public.artists where id = s.artist_id;
  if so.recording_id is not null then raise exception 'already registered'; end if;
  d := s.details; v_kind := d->'song'->>'kind'; v_ref := 'SUB-' || upper(substr(replace(s.id::text, '-', ''), 1, 12));
  v_model := case when d->>'payment' = 'free' then 'none' else p_terms->>'model' end;
  if d->>'payment' = 'royalty' and (coalesce(v_model, 'none') = 'none' or char_length(coalesce(p_terms->>'summary', '')) < 10) then raise exception 'enter the agreed payment terms'; end if;
  v_decl := 'Declaration signed in the portal by ' || s.declared_name || ' on ' || to_char(s.declared_at at time zone 'UTC', 'YYYY-MM-DD HH24:MI') || ' UTC, version ' || s.declaration_version || '. ';

  -- Who is giving the permission
  select * into v_label from public.labels where owner_profile_id = ar.manager_profile_id;
  select * into v_dist from public.distributors where owner_profile_id = ar.manager_profile_id;
  if v_label.id is not null then
    v_type := 'label'; select id into v_me from public.rights_holders where label_id = v_label.id;
    if v_me is null then insert into public.rights_holders (kind, legal_name, country_code, label_id) values ('label', v_label.name, v_label.country_code, v_label.id) returning id into v_me; end if;
  elsif v_dist.id is not null then
    v_type := 'distributor'; select id into v_me from public.rights_holders where distributor_id = v_dist.id;
    if v_me is null then insert into public.rights_holders (kind, legal_name, country_code, distributor_id) values ('distributor', v_dist.name, v_dist.country_code, v_dist.id) returning id into v_me; end if;
  else
    v_type := 'direct_artist'; select id into v_me from public.rights_holders where artist_id = ar.id;
    if v_me is null then insert into public.rights_holders (kind, legal_name, country_code, artist_id) values ('person', s.declared_name, ar.country_code, ar.id) returning id into v_me; end if;
  end if;

  insert into public.licence_agreements (reference, licensor_id, agreement_type, financial_model, financial_terms, worldwide, starts_on, ends_on, notes, created_by)
    values (v_ref, v_me, v_type, v_model, case when v_model = 'none' then '{}'::jsonb else jsonb_build_object('summary', left(p_terms->>'summary', 2000), 'artist_percent', p_terms->'artist_percent') end,
            (d->>'worldwide')::boolean, current_date, (d->>'ends_on')::date, 'From portal submission ' || s.id, s.submitted_by) returning id into v_agr;
  if not (d->>'worldwide')::boolean then
    insert into public.licence_territories (agreement_id, country_code) select v_agr, jsonb_array_elements_text(d->'territories');
  end if;
  insert into public.rights_evidence (agreement_id, kind, summary, submission_id, added_by) values (v_agr, 'ownership_declaration', v_decl || 'Grants Barak streaming' || case when (d->>'offline')::boolean then ' and offline downloads' else '' end || ' in the places listed.', s.id, auth.uid());
  for v_doc in select * from public.submission_documents where submission_id = s.id loop
    insert into public.rights_evidence (agreement_id, kind, summary, storage_key, sha256, submission_id, added_by)
      values (v_agr, case v_doc.kind when 'signed_agreement' then 'signed_agreement' else 'other' end, 'Uploaded paper (' || replace(v_doc.kind, '_', ' ') || '): ' || v_doc.file_name, v_doc.storage_key, v_doc.sha256, s.id, auth.uid());
  end loop;
  update public.licence_agreements set status = 'verified' where id = v_agr;

  -- The recording
  insert into public.recordings (title, isrc, recorded_year, recorded_country, source_name) values (so.title, so.isrc, (d->'master'->>'year')::int, d->'master'->>'country', 'Barak portal') returning id into v_rec;
  if (d->'master'->>'controlled')::boolean and lower(d->'master'->>'owner') = (select lower(legal_name) from public.rights_holders where id = v_me) then v_owner := v_me;
  else insert into public.rights_holders (kind, legal_name) values (case when v_type = 'direct_artist' and (d->'master'->>'controlled')::boolean then 'person' else 'label' end, d->'master'->>'owner') returning id into v_owner; end if;
  foreach k in array array['master', 'performer'] loop
    insert into public.ownership_splits (recording_id, right_type, rights_holder_id, share_percent, created_by) values (v_rec, k, case k when 'master' then v_owner else v_me end, 100, s.submitted_by) returning id into v_split;
    insert into public.rights_evidence (ownership_split_id, kind, summary, submission_id, added_by)
      values (v_split, 'ownership_declaration', v_decl || case k when 'master' then 'Recording owned by ' || (d->'master'->>'owner') || '.' else 'Every performer listed has agreed.' end, s.id, auth.uid());
    update public.ownership_splits set status = 'verified' where id = v_split;
    insert into public.track_rights (agreement_id, recording_id, right_type, streaming, reproduction, offline_download, status) values (v_agr, v_rec, k, true, true, (d->>'offline')::boolean, 'verified');
  end loop;
  for x in select * from jsonb_array_elements(d->'performers') loop
    insert into public.rights_holders (kind, legal_name) values ('person', x->>'name') returning id into v_who;
    insert into public.contributors (recording_id, rights_holder_id, role) values (v_rec, v_who, x->>'role');
  end loop;

  -- The written song
  insert into public.compositions (title, iswc, traditional, notes) values (coalesce(d->'song'->>'title', so.title), null, v_kind = 'traditional', concat_ws(' ', 'ISWC given: ' || (d->'song'->>'iswc'), d->'song'->>'note')) returning id into v_comp;
  insert into public.recording_compositions (recording_id, composition_id) values (v_rec, v_comp);
  if v_kind = 'traditional' then
    select id into v_who from public.rights_holders where kind = 'public_domain';
    if v_who is null then insert into public.rights_holders (kind, legal_name) values ('public_domain', 'Public domain') returning id into v_who; end if;
    insert into public.ownership_splits (composition_id, right_type, rights_holder_id, share_percent, created_by) values (v_comp, 'composition', v_who, 100, s.submitted_by) returning id into v_split;
    insert into public.rights_evidence (ownership_split_id, kind, summary, submission_id, added_by) values (v_split, 'public_domain_research', v_decl || (d->'song'->>'note'), s.id, auth.uid());
    update public.ownership_splits set status = 'verified' where id = v_split;
    v_mine := 100;
  else
    for w in select * from jsonb_array_elements(d->'song'->'writers') loop
      n := n + 1;
      if lower(w->>'name') = (select lower(legal_name) from public.rights_holders where id = v_me) then v_who := v_me;
      else insert into public.rights_holders (kind, legal_name) values ('person', w->>'name') returning id into v_who; end if;
      foreach k in array case w->>'role' when 'both' then array['composer', 'lyricist'] else array[w->>'role'] end loop
        insert into public.contributors (composition_id, rights_holder_id, role) values (v_comp, v_who, k) on conflict do nothing;
      end loop;
      if w->>'publisher' is not null then
        insert into public.rights_holders (kind, legal_name) values ('publisher', w->>'publisher') returning id into v_owner;
        insert into public.contributors (composition_id, rights_holder_id, role) values (v_comp, v_owner, 'publisher');
      end if;
      insert into public.ownership_splits (composition_id, right_type, rights_holder_id, share_percent, created_by) values (v_comp, 'composition', v_who, (w->>'share')::numeric, s.submitted_by) returning id into v_split;
      insert into public.rights_evidence (ownership_split_id, kind, summary, submission_id, added_by) values (v_split, 'ownership_declaration', v_decl || (w->>'name') || ' wrote ' || (w->>'share') || '%.', s.id, auth.uid());
      update public.ownership_splits set status = 'verified' where id = v_split;
      if (w->>'controlled')::boolean then v_mine := v_mine + (w->>'share')::numeric; continue; end if;
      -- Somebody else's share needs that person's own permission, with its own paper and terms.
      if coalesce(p_terms->>'writers_model', '') = '' then raise exception 'enter the terms for the other writers'; end if;
      insert into public.licence_agreements (reference, licensor_id, agreement_type, financial_model, financial_terms, worldwide, starts_on, ends_on, notes, created_by)
        values (v_ref || '-W' || n, v_who, 'publisher', p_terms->>'writers_model', jsonb_strip_nulls(jsonb_build_object('summary', left(p_terms->>'writers_summary', 2000))), (d->>'worldwide')::boolean, current_date, (d->>'ends_on')::date, 'From portal submission ' || s.id, s.submitted_by) returning id into v_agr2;
      insert into public.licence_territories (agreement_id, country_code) select v_agr2, jsonb_array_elements_text(d->'territories') where not (d->>'worldwide')::boolean;
      insert into public.rights_evidence (agreement_id, kind, summary, storage_key, sha256, submission_id, added_by)
        select v_agr2, 'signed_agreement', 'Written permission for ' || (w->>'name') || ': ' || dd.file_name, dd.storage_key, dd.sha256, s.id, auth.uid() from public.submission_documents dd where dd.submission_id = s.id and dd.kind = 'composition_permission';
      update public.licence_agreements set status = 'verified' where id = v_agr2;
      insert into public.track_rights (agreement_id, composition_id, right_type, share_percent, streaming, reproduction, offline_download, status) values (v_agr2, v_comp, 'composition', (w->>'share')::numeric, true, true, (d->>'offline')::boolean, 'verified');
    end loop;
  end if;
  if v_mine > 0 then
    insert into public.track_rights (agreement_id, composition_id, right_type, share_percent, streaming, reproduction, offline_download, status) values (v_agr, v_comp, 'composition', v_mine, true, true, (d->>'offline')::boolean, 'verified');
  end if;

  update public.artists set status = 'verified', verified_at = coalesce(verified_at, now()) where id = ar.id and status <> 'suspended';
  update public.songs set recording_id = v_rec, status = 'draft' where id = so.id; -- published by the next line, if the engine agrees
  perform public.admin_publish_song(so.id);
  update public.albums set status = 'published' where id = so.album_id and status = 'draft';
  update public.submissions set status = 'approved', reviewer_id = auth.uid(), reviewer_notes = null, decided_at = now() where id = s.id;
  insert into public.submission_events (submission_id, actor_id, event) values (s.id, auth.uid(), 'approved');
  insert into public.admin_audit_log (actor_id, action, entity, entity_id, after) values (auth.uid(), 'submission.approved', 'submissions', s.id, jsonb_build_object('checks', p_checks, 'agreement', v_ref));
  return jsonb_build_object('ok', true, 'agreement', v_ref);
end;
$$;

create or replace function public.admin_settle_claim(p_claim uuid, p_action text, p_note text)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  if not private.is_rights_admin() or auth.uid() is null then raise exception 'rights admins only'; end if;
  if p_action = 'pause' then update public.copyright_claims set blocking = true, status = 'investigating' where id = p_claim;
  elsif p_action = 'uphold' then update public.copyright_claims set blocking = true, status = 'upheld', resolution = p_note, resolved_by = auth.uid(), resolved_at = now() where id = p_claim;
  elsif p_action = 'dismiss' then
    if char_length(btrim(coalesce(p_note, ''))) < 5 then raise exception 'say why'; end if;
    update public.copyright_claims set status = 'dismissed', resolution = left(btrim(p_note), 2000), resolved_by = auth.uid(), resolved_at = now() where id = p_claim;
  else raise exception 'unknown action'; end if;
  if not found then raise exception 'claim not found'; end if;
end;
$$;

revoke all on all functions in schema private from public, anon;
grant execute on function private.is_portal_user() to authenticated, service_role;
do $$
declare f text;
begin
  for f in select p.oid::regprocedure::text from pg_proc p where p.pronamespace = 'public'::regnamespace
    and p.proname in ('portal_save_song', 'portal_submit_song', 'portal_withdraw_song', 'portal_save_artist', 'portal_report', 'portal_me', 'portal_finish_invite', 'admin_portal', 'admin_decline_request',
                      'admin_create_invite', 'admin_return_song', 'admin_approve_song', 'admin_settle_claim') loop
    execute 'revoke all on function ' || f || ' from public, anon, authenticated';
    if f like '%portal_finish_invite%' then execute 'grant execute on function ' || f || ' to service_role';
    else execute 'grant execute on function ' || f || ' to authenticated, service_role'; end if;
  end loop;
end
$$;
