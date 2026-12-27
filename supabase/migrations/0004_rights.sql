-- GOSPEL WORLD · M1 · Rights management
-- Rules enforced here, in the database:
--   1. A song cannot be published without a verified, in-date streaming licence.
--   2. Album artwork cannot be shown without a verified, in-date artwork licence.
--   3. Lyrics cannot be stored without a licence that allows lyrics.
--   4. Only admins (or the service role) can verify, revoke or expire a licence.
--   5. Losing the last valid licence takes the song down from the catalogue.

-- ---------------------------------------------------------------------------
-- Helper: true when the caller is the service role or an admin.
-- Used by triggers that guard rights decisions.
-- ---------------------------------------------------------------------------
create or replace function public.is_rights_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(auth.role(), '') = 'service_role'
      or public.has_role(auth.uid(), 'admin');
$$;

-- ---------------------------------------------------------------------------
-- Music licences. One licence covers either one song or one album's artwork.
-- ---------------------------------------------------------------------------
create table public.music_licences (
  id                      uuid primary key default gen_random_uuid(),
  song_id                 uuid references public.songs(id) on delete cascade,
  album_id                uuid references public.albums(id) on delete cascade,
  rights_holder_name      text not null check (char_length(rights_holder_name) between 1 and 200),
  rights_holder_type      text not null
                            check (rights_holder_type in ('artist', 'label', 'publisher',
                                                          'cc_author', 'public_domain', 'other')),
  permission_source       text not null
                            check (permission_source in ('direct_artist_licence', 'label_agreement',
                                                         'creative_commons', 'public_domain')),
  cc_licence_code         text check (cc_licence_code is null or cc_licence_code in
                            ('CC-BY-4.0', 'CC-BY-SA-4.0', 'CC-BY-NC-4.0', 'CC0-1.0')),
  document_key           text,
  scope                   text not null check (scope in ('audio', 'artwork')),
  streaming_allowed       boolean not null default false,
  offline_allowed         boolean not null default false,
  commercial_use_allowed  boolean not null default false,
  lyrics_allowed          boolean not null default false,
  worldwide               boolean not null default false,
  territories             char(2)[] not null default '{}',
  excluded_territories    char(2)[] not null default '{}',
  valid_from              date not null,
  valid_until             date,
  status                  text not null default 'pending'
                            check (status in ('pending', 'verified', 'rejected', 'expired', 'revoked')),
  verified_by             uuid references auth.users(id),
  verified_at             timestamptz,
  notes                   text,
  created_by              uuid references auth.users(id),
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now(),

  -- Exactly one subject: a song (audio) or an album (artwork).
  constraint licence_one_subject check ((song_id is not null) <> (album_id is not null)),
  constraint licence_scope_matches_subject check (
    (scope = 'audio' and song_id is not null) or (scope = 'artwork' and album_id is not null)
  ),
  constraint licence_territory_scope check (worldwide or cardinality(territories) > 0),
  constraint licence_cc_code_required check (
    permission_source <> 'creative_commons' or cc_licence_code is not null
  ),
  constraint licence_dates_ordered check (valid_until is null or valid_until > valid_from),
  constraint licence_offline_needs_streaming check (offline_allowed = false or streaming_allowed = true),
  constraint licence_lyrics_only_for_audio check (lyrics_allowed = false or scope = 'audio'),
  constraint licence_verified_has_decision check (
    status <> 'verified' or (verified_by is not null and verified_at is not null)
  ),
  constraint licence_no_worldwide_and_list_conflict check (
    not (worldwide and cardinality(territories) > 0)
  )
);

create index music_licences_song_idx on public.music_licences (song_id, status);
create index music_licences_album_idx on public.music_licences (album_id, status);
create index music_licences_territories_idx on public.music_licences using gin (territories);
create index music_licences_excluded_idx on public.music_licences using gin (excluded_territories);

create trigger music_licences_set_updated_at
  before update on public.music_licences
  for each row execute function public.set_updated_at();

-- Every territory code must be a real country.
create or replace function public.validate_licence_territories()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if exists (
    select 1 from unnest(new.territories || new.excluded_territories) as t(code)
    where not exists (select 1 from public.countries c where c.iso_alpha2 = t.code)
  ) then
    raise exception 'licence references an unknown territory code';
  end if;
  return new;
end;
$$;

create trigger music_licences_validate_territories
  before insert or update of territories, excluded_territories on public.music_licences
  for each row execute function public.validate_licence_territories();

-- Only admins or the service role may create a verified licence, change a
-- rights decision, or set verification fields. Artists may create pending ones.
create or replace function public.guard_licence_decisions()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if public.is_rights_admin() then
    return new;
  end if;

  if tg_op = 'INSERT' then
    if new.status <> 'pending' or new.verified_by is not null or new.verified_at is not null then
      raise exception 'only rights admins can set a licence decision';
    end if;
    return new;
  end if;

  -- UPDATE by a non-admin: decision fields are frozen.
  if new.status is distinct from old.status
     or new.verified_by is distinct from old.verified_by
     or new.verified_at is distinct from old.verified_at
     or new.streaming_allowed is distinct from old.streaming_allowed
     or new.offline_allowed is distinct from old.offline_allowed
     or new.lyrics_allowed is distinct from old.lyrics_allowed
     or new.territories is distinct from old.territories
     or new.excluded_territories is distinct from old.excluded_territories
     or new.worldwide is distinct from old.worldwide
     or new.valid_from is distinct from old.valid_from
     or new.valid_until is distinct from old.valid_until then
    raise exception 'only rights admins can change a licence decision';
  end if;
  return new;
end;
$$;

create trigger music_licences_guard_decisions
  before insert or update on public.music_licences
  for each row execute function public.guard_licence_decisions();

-- Now that licences exist, link artwork and lyrics to them.
alter table public.album_artwork
  add column licence_id uuid references public.music_licences(id) on delete restrict;
alter table public.lyrics
  add constraint lyrics_licence_fk foreign key (licence_id)
    references public.music_licences(id) on delete restrict;

-- ---------------------------------------------------------------------------
-- Entitlement: can this song be streamed or downloaded here, now?
-- Called by Edge Functions with the service role. Not exposed to clients.
-- ---------------------------------------------------------------------------
create or replace function public.can_stream(
  p_song_id uuid,
  p_country char(2),
  p_purpose text,
  p_at timestamptz default now()
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.songs s
    join public.music_licences l on l.song_id = s.id
    where s.id = p_song_id
      and s.status = 'published'
      and l.status = 'verified'
      and p_purpose in ('stream', 'offline')
      and (p_purpose <> 'stream' or l.streaming_allowed)
      and (p_purpose <> 'offline' or l.offline_allowed)
      and (l.worldwide or (p_country is not null and p_country = any (l.territories)))
      and (p_country is null or not (p_country = any (l.excluded_territories)))
      and l.valid_from <= (p_at at time zone 'UTC')::date
      and (l.valid_until is null or l.valid_until >= (p_at at time zone 'UTC')::date)
  );
$$;

-- Artwork visibility uses the same date rules, for album artwork licences.
create or replace function public.can_show_artwork(p_album_id uuid, p_at timestamptz default now())
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.music_licences l
    where l.album_id = p_album_id
      and l.scope = 'artwork'
      and l.status = 'verified'
      and l.valid_from <= (p_at at time zone 'UTC')::date
      and (l.valid_until is null or l.valid_until >= (p_at at time zone 'UTC')::date)
  );
$$;

-- ---------------------------------------------------------------------------
-- Publish gate: a song may only become published with a live streaming licence.
-- ---------------------------------------------------------------------------
create or replace function public.enforce_publish_rights()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status = 'published'
     and (tg_op = 'INSERT' or old.status is distinct from 'published') then
    if not exists (
      select 1 from public.music_licences l
      where l.song_id = new.id
        and l.status = 'verified'
        and l.streaming_allowed
        and l.valid_from <= current_date
        and (l.valid_until is null or l.valid_until >= current_date)
    ) then
      raise exception 'song % cannot be published without a verified, in-date streaming licence', new.id;
    end if;
  end if;
  return new;
end;
$$;

create trigger songs_enforce_publish_rights
  before insert or update of status on public.songs
  for each row execute function public.enforce_publish_rights();

-- Losing the last live licence takes the song down. Runs on status changes
-- and on the daily expiry sweep below.
create or replace function public.takedown_if_unlicensed(p_song_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not exists (
    select 1 from public.music_licences l
    where l.song_id = p_song_id
      and l.status = 'verified'
      and l.streaming_allowed
      and l.valid_from <= current_date
      and (l.valid_until is null or l.valid_until >= current_date)
  ) then
    update public.songs
       set status = 'taken_down'
     where id = p_song_id and status = 'published';
  end if;
end;
$$;

create or replace function public.licence_status_takedown()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.song_id is not null
     and (tg_op = 'UPDATE')
     and (new.status in ('expired', 'revoked', 'rejected')
          or new.valid_until is distinct from old.valid_until
          or new.streaming_allowed is distinct from old.streaming_allowed) then
    perform public.takedown_if_unlicensed(new.song_id);
  end if;
  return new;
end;
$$;

create trigger music_licences_takedown
  after update on public.music_licences
  for each row execute function public.licence_status_takedown();

-- Daily sweep for licences whose end date has passed. Scheduled via pg_cron (M1 follow-up).
create or replace function public.sweep_expired_licences()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  affected integer := 0;
  r record;
begin
  for r in
    select distinct l.song_id
    from public.music_licences l
    where l.song_id is not null
      and l.status = 'verified'
      and l.valid_until is not null
      and l.valid_until < current_date
  loop
    update public.music_licences
       set status = 'expired'
     where song_id = r.song_id and status = 'verified'
       and valid_until is not null and valid_until < current_date;
    perform public.takedown_if_unlicensed(r.song_id);
    affected := affected + 1;
  end loop;
  return affected;
end;
$$;

-- ---------------------------------------------------------------------------
-- Lyrics gate: lyrics need a verified licence for that song that allows lyrics.
-- ---------------------------------------------------------------------------
create or replace function public.enforce_lyrics_rights()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not exists (
    select 1 from public.music_licences l
    where l.id = new.licence_id
      and l.song_id = new.song_id
      and l.scope = 'audio'
      and l.lyrics_allowed
      and l.status = 'verified'
  ) then
    raise exception 'lyrics require a verified licence that allows lyrics for this song';
  end if;
  return new;
end;
$$;

create trigger lyrics_enforce_rights
  before insert or update on public.lyrics
  for each row execute function public.enforce_lyrics_rights();

-- Artwork licence must be an artwork licence for the same album.
create or replace function public.enforce_artwork_rights()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.licence_id is null or not exists (
    select 1 from public.music_licences l
    where l.id = new.licence_id and l.album_id = new.album_id and l.scope = 'artwork'
  ) then
    raise exception 'artwork requires an artwork licence for the same album';
  end if;
  return new;
end;
$$;

create trigger album_artwork_enforce_rights
  before insert or update on public.album_artwork
  for each row execute function public.enforce_artwork_rights();
