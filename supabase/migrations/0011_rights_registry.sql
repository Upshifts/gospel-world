-- BARAK · Rights Phase 2 · Rights registry
--
-- A sound recording (master) and a composition (words and music) are separate
-- assets. Each has its own owners, its own permissions and its own evidence.
-- Nothing is ever assumed from the fact that somebody uploaded a file.
--
-- Reused, not duplicated:  songs = tracks · admin_audit_log = audit_logs
--   copyright_reports + takedown_actions = takedown requests and their outcome

-- ---------------------------------------------------------------------------
-- Who can own or represent rights
-- ---------------------------------------------------------------------------
create table public.distributors (
  id                uuid primary key default gen_random_uuid(),
  name              text not null check (char_length(name) between 1 and 160),
  country_code      char(2) references public.countries(iso_alpha2),
  owner_profile_id  uuid references public.profiles(id) on delete set null,
  created_at        timestamptz not null default now()
);

create table public.rights_holders (
  id              uuid primary key default gen_random_uuid(),
  kind            text not null check (kind in ('person', 'group', 'label', 'distributor', 'publisher',
                                                'collective_society', 'public_domain')),
  legal_name      text not null check (char_length(legal_name) between 1 and 200),
  country_code    char(2) references public.countries(iso_alpha2),
  death_year      integer check (death_year between 1000 and 2200),
  ipi             text check (ipi is null or ipi ~ '^[0-9]{9,11}$'),
  isni            text check (isni is null or isni ~ '^[0-9]{15}[0-9X]$'),
  artist_id       uuid references public.artists(id) on delete set null,
  label_id        uuid references public.labels(id) on delete set null,
  distributor_id  uuid references public.distributors(id) on delete set null,
  notes           text,
  created_at      timestamptz not null default now(),
  constraint rights_holder_links check (num_nonnulls(artist_id, label_id, distributor_id) <= 1),
  constraint rights_holder_death_is_person check (death_year is null or kind = 'person')
);
create unique index rights_holders_one_public_domain on public.rights_holders (kind) where kind = 'public_domain';
create index rights_holders_name_idx on public.rights_holders (lower(legal_name));
create index rights_holders_artist_idx on public.rights_holders (artist_id);
create index rights_holders_label_idx on public.rights_holders (label_id);
create index rights_holders_distributor_idx on public.rights_holders (distributor_id);

-- ---------------------------------------------------------------------------
-- The two assets
-- ---------------------------------------------------------------------------
create table public.recordings (
  id                       uuid primary key default gen_random_uuid(),
  title                    text not null check (char_length(title) between 1 and 200),
  isrc                     text unique check (isrc is null or isrc ~ '^[A-Z]{2}[A-Z0-9]{3}[0-9]{7}$'),
  recorded_year            integer check (recorded_year between 1857 and 2200),
  published_year           integer check (published_year between 1857 and 2200),
  recorded_country         char(2) references public.countries(iso_alpha2),
  original_release         text,
  source_name              text,
  source_url               text check (source_url is null or source_url ~ '^https://'),
  performer_permission_required boolean not null default true,
  performer_waiver_reason  text,
  created_at               timestamptz not null default now(),
  updated_at               timestamptz not null default now(),
  constraint recording_waiver_needs_reason
    check (performer_permission_required or char_length(performer_waiver_reason) >= 10)
);

create table public.compositions (
  id              uuid primary key default gen_random_uuid(),
  title           text not null check (char_length(title) between 1 and 200),
  iswc            text unique check (iswc is null or iswc ~ '^T[0-9]{10}$'),
  published_year  integer check (published_year between 1000 and 2200),
  traditional     boolean not null default false,
  notes           text,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);

-- A medley records more than one composition.
create table public.recording_compositions (
  recording_id    uuid not null references public.recordings(id) on delete cascade,
  composition_id  uuid not null references public.compositions(id) on delete restrict,
  position        integer not null default 1 check (position > 0),
  primary key (recording_id, composition_id)
);
create index recording_compositions_comp_idx on public.recording_compositions (composition_id);

-- A track in the app plays one recording. Without the link it can never be cleared.
alter table public.songs add column recording_id uuid references public.recordings(id) on delete restrict;
create index songs_recording_idx on public.songs (recording_id);

-- Everyone credited, whether or not they own anything.
create table public.contributors (
  id                uuid primary key default gen_random_uuid(),
  recording_id      uuid references public.recordings(id) on delete cascade,
  composition_id    uuid references public.compositions(id) on delete cascade,
  rights_holder_id  uuid not null references public.rights_holders(id) on delete restrict,
  role              text not null,
  created_at        timestamptz not null default now(),
  constraint contributor_role_fits_asset check (
    (recording_id is not null and composition_id is null
       and role in ('performer', 'featured_performer', 'conductor', 'producer', 'accompanist'))
    or (composition_id is not null and recording_id is null
       and role in ('composer', 'lyricist', 'arranger', 'translator', 'publisher'))),
  unique nulls not distinct (recording_id, composition_id, rights_holder_id, role)
);
create index contributors_holder_idx on public.contributors (rights_holder_id);
create index contributors_composition_idx on public.contributors (composition_id);

-- ---------------------------------------------------------------------------
-- Who owns how much of what. A claim is only a claim until it is verified.
-- ---------------------------------------------------------------------------
create table public.ownership_splits (
  id                uuid primary key default gen_random_uuid(),
  recording_id      uuid references public.recordings(id) on delete restrict,
  composition_id    uuid references public.compositions(id) on delete restrict,
  right_type        text not null check (right_type in ('master', 'performer', 'composition')),
  rights_holder_id  uuid not null references public.rights_holders(id) on delete restrict,
  share_percent     numeric(6,3) not null check (share_percent > 0 and share_percent <= 100),
  territories       char(2)[] check (territories is null or cardinality(territories) > 0),
  status            text not null default 'claimed' check (status in ('claimed', 'verified', 'rejected')),
  verified_by       uuid,
  verified_at       timestamptz,
  notes             text,
  created_by        uuid,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now(),
  constraint split_right_fits_asset check (
    (right_type = 'composition' and composition_id is not null and recording_id is null)
    or (right_type in ('master', 'performer') and recording_id is not null and composition_id is null)),
  constraint split_verified_has_decision check (status <> 'verified' or (verified_by is not null and verified_at is not null))
);
create index ownership_splits_recording_idx on public.ownership_splits (recording_id, right_type);
create index ownership_splits_composition_idx on public.ownership_splits (composition_id);
create index ownership_splits_holder_idx on public.ownership_splits (rights_holder_id);

-- ---------------------------------------------------------------------------
-- Agreements: who gave permission, where, from when until when, on what terms.
-- The financial model has no default: every contract must state its own.
-- ---------------------------------------------------------------------------
create table public.licence_agreements (
  id                uuid primary key default gen_random_uuid(),
  reference         text not null unique check (char_length(reference) between 3 and 80),
  licensor_id       uuid not null references public.rights_holders(id) on delete restrict,
  agreement_type    text not null check (agreement_type in ('direct_artist', 'label', 'distributor', 'publisher',
                                                            'collective_society', 'creative_commons', 'public_domain')),
  cc_licence_code   text check (cc_licence_code is null or cc_licence_code in
                      ('CC-BY-4.0', 'CC-BY-SA-4.0', 'CC-BY-NC-4.0', 'CC0-1.0')),
  financial_model   text not null check (financial_model in ('none', 'revenue_pool', 'fixed_annual_fee', 'minimum_guarantee',
                                                             'revenue_share', 'per_usage', 'society_fee')),
  financial_terms   jsonb not null default '{}'::jsonb check (jsonb_typeof(financial_terms) = 'object'),
  worldwide         boolean not null default false,
  starts_on         date not null,
  ends_on           date,
  status            text not null default 'pending'
                      check (status in ('draft', 'pending', 'verified', 'rejected', 'expired', 'terminated')),
  verified_by       uuid,
  verified_at       timestamptz,
  notes             text,
  created_by        uuid,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now(),
  constraint agreement_dates_ordered check (ends_on is null or ends_on >= starts_on),
  constraint agreement_cc_code check (agreement_type <> 'creative_commons' or cc_licence_code is not null),
  constraint agreement_verified_has_decision check (status <> 'verified' or (verified_by is not null and verified_at is not null))
);
create index licence_agreements_licensor_idx on public.licence_agreements (licensor_id);
create index licence_agreements_expiry_idx on public.licence_agreements (ends_on) where status = 'verified' and ends_on is not null;

create table public.licence_territories (
  id            uuid primary key default gen_random_uuid(),
  agreement_id  uuid not null references public.licence_agreements(id) on delete cascade,
  country_code  char(2) not null references public.countries(iso_alpha2),
  allowed       boolean not null default true,
  unique (agreement_id, country_code)
);

-- What an agreement actually permits, asset by asset. One catalogue agreement
-- can cover many recordings, each with different permissions.
create table public.track_rights (
  id                uuid primary key default gen_random_uuid(),
  agreement_id      uuid not null references public.licence_agreements(id) on delete cascade,
  recording_id      uuid references public.recordings(id) on delete restrict,
  composition_id    uuid references public.compositions(id) on delete restrict,
  right_type        text not null check (right_type in ('master', 'performer', 'composition')),
  share_percent     numeric(6,3) not null default 100 check (share_percent > 0 and share_percent <= 100),
  streaming         boolean not null default false,
  reproduction      boolean not null default false,
  offline_download  boolean not null default false,
  status            text not null default 'pending' check (status in ('pending', 'verified', 'rejected', 'terminated')),
  verified_by       uuid,
  verified_at       timestamptz,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now(),
  constraint track_right_fits_asset check (
    (right_type = 'composition' and composition_id is not null and recording_id is null)
    or (right_type in ('master', 'performer') and recording_id is not null and composition_id is null)),
  constraint track_right_offline_needs_copy check (not offline_download or (streaming and reproduction)),
  constraint track_right_verified_has_decision check (status <> 'verified' or (verified_by is not null and verified_at is not null)),
  unique nulls not distinct (agreement_id, recording_id, composition_id, right_type)
);
create index track_rights_recording_idx on public.track_rights (recording_id, right_type);
create index track_rights_composition_idx on public.track_rights (composition_id);

-- Offline rules per permission. No row means the safe defaults apply (Phase 5).
create table public.offline_download_permissions (
  track_right_id       uuid primary key references public.track_rights(id) on delete cascade,
  expires_after_days   integer not null default 30 check (expires_after_days between 1 and 365),
  max_devices          integer not null default 1 check (max_devices between 1 and 10),
  recheck_every_days   integer not null default 7 check (recheck_every_days between 1 and 30),
  separate_fee         boolean not null default false,
  created_at           timestamptz not null default now()
);

-- Proof. Private: signed papers and research notes are for rights admins only.
create table public.rights_evidence (
  id                   uuid primary key default gen_random_uuid(),
  agreement_id         uuid references public.licence_agreements(id) on delete restrict,
  ownership_split_id   uuid references public.ownership_splits(id) on delete restrict,
  kind                 text not null check (kind in ('signed_agreement', 'ownership_declaration', 'registry_extract',
                                                     'archive_record', 'public_domain_research', 'correspondence', 'other')),
  summary              text not null check (char_length(summary) between 10 and 4000),
  storage_key          text,
  source_url           text check (source_url is null or source_url ~ '^https://'),
  sha256               text check (sha256 is null or sha256 ~ '^[a-f0-9]{64}$'),
  added_by             uuid,
  created_at           timestamptz not null default now(),
  constraint evidence_one_subject check (num_nonnulls(agreement_id, ownership_split_id) = 1),
  constraint evidence_points_somewhere check (storage_key is not null or source_url is not null),
  constraint evidence_file_has_hash check (storage_key is null or sha256 is not null)
);
create index rights_evidence_agreement_idx on public.rights_evidence (agreement_id);
create index rights_evidence_split_idx on public.rights_evidence (ownership_split_id);

-- Disputes. While a blocking claim is open the recording is not available anywhere.
create table public.copyright_claims (
  id               uuid primary key default gen_random_uuid(),
  recording_id     uuid references public.recordings(id) on delete restrict,
  composition_id   uuid references public.compositions(id) on delete restrict,
  report_id        uuid references public.copyright_reports(id) on delete set null,
  claim_type       text not null check (claim_type in ('ownership_dispute', 'unauthorised_upload', 'sample_clearance',
                                                       'licence_terminated', 'rights_expired', 'other')),
  claimant_name    text not null check (char_length(claimant_name) between 1 and 200),
  description      text not null check (char_length(description) between 10 and 5000),
  blocking         boolean not null default true,
  status           text not null default 'open'
                     check (status in ('open', 'investigating', 'counter_notice', 'upheld', 'dismissed', 'withdrawn')),
  resolution       text,
  resolved_by      uuid,
  resolved_at      timestamptz,
  created_by       uuid,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  constraint claim_one_asset check (num_nonnulls(recording_id, composition_id) = 1),
  constraint claim_resolution check (status not in ('dismissed', 'withdrawn')
                                     or (resolved_by is not null and resolved_at is not null and resolution is not null))
);
create index copyright_claims_recording_idx on public.copyright_claims (recording_id) where blocking;
create index copyright_claims_composition_idx on public.copyright_claims (composition_id) where blocking;
create index copyright_claims_report_idx on public.copyright_claims (report_id);

-- ---------------------------------------------------------------------------
-- Rules the database enforces
-- ---------------------------------------------------------------------------

-- Only a rights admin can decide. The time is always the database's own.
create or replace function private.guard_rights_decision()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if not private.is_rights_admin() then
    if tg_op = 'UPDATE' or new.status not in ('claimed', 'pending', 'draft') then
      raise exception 'only rights admins can decide on rights records';
    end if;
    new.verified_by := null;
    new.verified_at := null;
    return new;
  end if;
  if new.status = 'verified' and (tg_op = 'INSERT' or old.status is distinct from 'verified') then
    new.verified_by := coalesce(auth.uid(), new.verified_by);
    new.verified_at := now();
  end if;
  return new;
end;
$$;

-- Verification needs proof on file: an agreement or ownership split cannot be
-- marked verified until evidence has been attached to it.
create or replace function private.require_rights_evidence()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if new.status = 'verified' and (tg_op = 'INSERT' or old.status is distinct from 'verified') then
    if not exists (
      select 1 from public.rights_evidence e
      where (tg_table_name = 'licence_agreements' and e.agreement_id = new.id)
         or (tg_table_name = 'ownership_splits' and e.ownership_split_id = new.id)
    ) then
      raise exception '% cannot be verified without evidence', tg_table_name;
    end if;
  end if;
  return new;
end;
$$;

-- Verified shares of one right can never add up to more than 100% in any country.
create or replace function private.check_ownership_total()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if new.status <> 'verified' then return new; end if;
  perform pg_advisory_xact_lock(hashtextextended(coalesce(new.recording_id, new.composition_id)::text || new.right_type, 0));
  if exists (
    with s as (
      select o.territories, o.share_percent from public.ownership_splits o
      where o.status = 'verified' and o.right_type = new.right_type and o.id <> new.id
        and o.recording_id is not distinct from new.recording_id
        and o.composition_id is not distinct from new.composition_id
      union all select new.territories, new.share_percent
    ), places as (
      select null::char(2) as cc union select distinct unnest(s.territories) from s where s.territories is not null
    )
    select 1 from places p join s on s.territories is null or p.cc = any (s.territories)
    group by p.cc having sum(s.share_percent) > 100
  ) then
    raise exception 'verified ownership would exceed 100 percent';
  end if;
  return new;
end;
$$;

-- A permission can only be verified under a verified agreement, for a share
-- whose ownership has itself been verified.
create or replace function private.check_track_right()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if new.status <> 'verified' then return new; end if;
  if not exists (select 1 from public.licence_agreements a where a.id = new.agreement_id and a.status = 'verified') then
    raise exception 'the agreement must be verified first';
  end if;
  if coalesce((
    select sum(o.share_percent) from public.ownership_splits o
    where o.status = 'verified' and o.right_type = new.right_type
      and o.recording_id is not distinct from new.recording_id
      and o.composition_id is not distinct from new.composition_id
  ), 0) < new.share_percent then
    raise exception 'ownership of this right has not been verified';
  end if;
  return new;
end;
$$;

create or replace function private.check_split_territories()
returns trigger language plpgsql set search_path = ''
as $$
begin
  if exists (select 1 from unnest(new.territories) t(code)
             where not exists (select 1 from public.countries c where c.iso_alpha2 = t.code)) then
    raise exception 'unknown territory code';
  end if;
  return new;
end;
$$;

-- If verified ownership is withdrawn, permissions that relied on it go back to review.
create or replace function private.on_ownership_withdrawn()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  update public.track_rights tr set status = 'pending'
   where tr.status = 'verified' and tr.right_type = old.right_type
     and tr.recording_id is not distinct from old.recording_id
     and tr.composition_id is not distinct from old.composition_id;
  return null;
end;
$$;
create trigger y_withdrawn after update on public.ownership_splits
  for each row when (old.status = 'verified' and (new.status <> 'verified' or new.share_percent < old.share_percent))
  execute function private.on_ownership_withdrawn();

-- Every change to a rights record is written to the append-only audit log.
create or replace function private.audit_rights_change()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare
  v_old jsonb := case when tg_op <> 'INSERT' then to_jsonb(old) end;
  v_new jsonb := case when tg_op <> 'DELETE' then to_jsonb(new) end;
  v_row jsonb := coalesce(v_new, v_old);
begin
  insert into public.admin_audit_log (actor_id, action, entity, entity_id, before, after)
  values (auth.uid(), tg_table_name || '.' || lower(tg_op), tg_table_name,
          coalesce(v_row->>'id', v_row->>'track_right_id', v_row->>'recording_id')::uuid, v_old, v_new);
  return null;
end;
$$;

create trigger a_guard before insert or update on public.ownership_splits   for each row execute function private.guard_rights_decision();
create trigger a_guard before insert or update on public.licence_agreements for each row execute function private.guard_rights_decision();
create trigger a_guard before insert or update on public.track_rights       for each row execute function private.guard_rights_decision();
create trigger b_evidence before insert or update on public.ownership_splits   for each row execute function private.require_rights_evidence();
create trigger b_evidence before insert or update on public.licence_agreements for each row execute function private.require_rights_evidence();
create trigger c_total before insert or update on public.ownership_splits for each row execute function private.check_ownership_total();
create trigger c_places before insert or update on public.ownership_splits for each row execute function private.check_split_territories();
create trigger c_ready before insert or update on public.track_rights for each row execute function private.check_track_right();

create trigger evidence_append_only before update or delete on public.rights_evidence
  for each row execute function public.forbid_mutation();

do $$
declare t text;
begin
  foreach t in array array['recordings', 'compositions', 'ownership_splits', 'licence_agreements', 'track_rights', 'copyright_claims'] loop
    execute format('create trigger set_updated_at before update on public.%I for each row execute function public.set_updated_at()', t);
  end loop;
  foreach t in array array['distributors', 'rights_holders', 'recordings', 'compositions', 'recording_compositions', 'contributors',
                           'ownership_splits', 'licence_agreements', 'licence_territories', 'track_rights',
                           'offline_download_permissions', 'rights_evidence', 'copyright_claims'] loop
    execute format('create trigger z_audit after insert or update or delete on public.%I for each row execute function private.audit_rights_change()', t);
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
    execute format('grant all on public.%I to service_role', t);
    -- Rights admins work through the API as themselves, so the audit log names them.
    execute format('grant select, insert, update on public.%I to authenticated', t);
    execute format('create policy rights_admin_all on public.%I for all to authenticated using ((select private.is_rights_admin())) with check ((select private.is_rights_admin()))', t);
  end loop;
end
$$;
grant delete on public.licence_territories, public.recording_compositions, public.contributors to authenticated;
revoke update on public.rights_evidence from authenticated;

-- An artist can see the rights records of their own songs, and nobody else's.
-- Evidence, claims against them, agreements and financial terms stay with rights admins until Phase 4.
create or replace function private.owns_recording(_recording_id uuid)
returns boolean language sql stable security definer set search_path = ''
as $$ select exists (select 1 from public.songs s where s.recording_id = _recording_id and private.owns_song(s.id)); $$;

create policy owner_reads_recording on public.recordings for select to authenticated using (private.owns_recording(id));
create policy owner_reads_rights on public.track_rights for select to authenticated using (recording_id is not null and private.owns_recording(recording_id));
create policy owner_reads_splits on public.ownership_splits for select to authenticated using (recording_id is not null and private.owns_recording(recording_id));

revoke all on all functions in schema private from public, anon;
grant execute on function private.owns_recording(uuid) to authenticated, service_role;
