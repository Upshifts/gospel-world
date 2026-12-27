-- GOSPEL WORLD · M1 · Submissions, moderation, library and analytics

-- ---------------------------------------------------------------------------
-- Submissions: artist requests to publish an album or song.
-- ---------------------------------------------------------------------------
create table public.submissions (
  id              uuid primary key default gen_random_uuid(),
  artist_id       uuid not null references public.artists(id) on delete cascade,
  submitted_by    uuid not null references auth.users(id),
  kind            text not null check (kind in ('song', 'album')),
  album_id        uuid references public.albums(id) on delete cascade,
  song_id         uuid references public.songs(id) on delete cascade,
  status          text not null default 'draft'
                    check (status in ('draft', 'submitted', 'in_review', 'changes_requested',
                                      'approved', 'rejected', 'withdrawn')),
  reviewer_id     uuid references auth.users(id),
  reviewer_notes  text,
  submitted_at    timestamptz,
  decided_at      timestamptz,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  constraint submissions_target check (
    (kind = 'song' and song_id is not null and album_id is null) or
    (kind = 'album' and album_id is not null and song_id is null)
  )
);
create index submissions_artist_idx on public.submissions (artist_id, status);
create index submissions_status_idx on public.submissions (status);

create trigger submissions_set_updated_at
  before update on public.submissions
  for each row execute function public.set_updated_at();

-- Append-only history shown to the artist.
create table public.submission_events (
  id             uuid primary key default gen_random_uuid(),
  submission_id  uuid not null references public.submissions(id) on delete cascade,
  actor_id       uuid references auth.users(id),
  event          text not null check (char_length(event) between 1 and 60),
  note           text,
  created_at     timestamptz not null default now()
);
create index submission_events_submission_idx on public.submission_events (submission_id, created_at);

-- ---------------------------------------------------------------------------
-- Copyright complaints and takedowns.
-- ---------------------------------------------------------------------------
create table public.copyright_reports (
  id                          uuid primary key default gen_random_uuid(),
  reporter_name               text not null check (char_length(reporter_name) between 1 and 200),
  reporter_email              text not null check (reporter_email like '%_@_%.__%'),
  reporter_is_rights_holder   boolean not null default false,
  target_song_id              uuid references public.songs(id) on delete set null,
  target_album_id             uuid references public.albums(id) on delete set null,
  description                 text not null check (char_length(description) between 10 and 5000),
  evidence_key                text,
  status                      text not null default 'received'
                                check (status in ('received', 'under_review', 'upheld',
                                                  'rejected', 'counter_notice', 'reinstated')),
  actioned_by                 uuid references auth.users(id),
  actioned_at                 timestamptz,
  created_at                  timestamptz not null default now(),
  constraint copyright_report_has_target check (
    target_song_id is not null or target_album_id is not null
  )
);
create index copyright_reports_status_idx on public.copyright_reports (status, created_at);

create table public.takedown_actions (
  id          uuid primary key default gen_random_uuid(),
  report_id   uuid references public.copyright_reports(id) on delete set null,
  song_id     uuid references public.songs(id) on delete set null,
  action      text not null check (action in ('takedown', 'reinstate')),
  reason      text,
  actioned_by uuid references auth.users(id),
  created_at  timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- Append-only audit log of administrative actions.
-- ---------------------------------------------------------------------------
create table public.admin_audit_log (
  id          bigint generated always as identity primary key,
  actor_id    uuid references auth.users(id),
  action      text not null check (char_length(action) between 1 and 80),
  entity      text not null check (char_length(entity) between 1 and 60),
  entity_id   uuid,
  before      jsonb,
  after       jsonb,
  created_at  timestamptz not null default now()
);
create index admin_audit_log_entity_idx on public.admin_audit_log (entity, entity_id);

-- Block UPDATE and DELETE on append-only tables, for every role.
create or replace function public.forbid_mutation()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  raise exception 'table % is append-only', tg_table_name;
end;
$$;

create trigger admin_audit_log_append_only
  before update or delete on public.admin_audit_log
  for each row execute function public.forbid_mutation();

create trigger submission_events_append_only
  before update or delete on public.submission_events
  for each row execute function public.forbid_mutation();

create trigger takedown_actions_append_only
  before update or delete on public.takedown_actions
  for each row execute function public.forbid_mutation();

-- ---------------------------------------------------------------------------
-- Library: playlists, favourites, follows and listening history.
-- ---------------------------------------------------------------------------
create table public.playlists (
  id           uuid primary key default gen_random_uuid(),
  owner_id     uuid not null references auth.users(id) on delete cascade,
  title        text not null check (char_length(title) between 1 and 120),
  description  text check (description is null or char_length(description) <= 2000),
  cover_key    text,
  visibility   text not null default 'private' check (visibility in ('private', 'unlisted', 'public')),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);
create index playlists_owner_idx on public.playlists (owner_id);

create trigger playlists_set_updated_at
  before update on public.playlists
  for each row execute function public.set_updated_at();

create table public.playlist_items (
  id           uuid primary key default gen_random_uuid(),
  playlist_id  uuid not null references public.playlists(id) on delete cascade,
  song_id      uuid not null references public.songs(id) on delete cascade,
  position     integer not null check (position >= 0),
  added_by     uuid references auth.users(id),
  added_at     timestamptz not null default now(),
  constraint playlist_items_position_unique unique (playlist_id, position) deferrable initially deferred
);
create index playlist_items_song_idx on public.playlist_items (song_id);

create table public.favourite_songs (
  user_id     uuid not null references auth.users(id) on delete cascade,
  song_id     uuid not null references public.songs(id) on delete cascade,
  created_at  timestamptz not null default now(),
  primary key (user_id, song_id)
);

create table public.follows (
  user_id     uuid not null references auth.users(id) on delete cascade,
  artist_id   uuid not null references public.artists(id) on delete cascade,
  created_at  timestamptz not null default now(),
  primary key (user_id, artist_id)
);

-- Visible and deletable by the user only. No device identifiers are stored.
create table public.listening_history (
  id               uuid primary key default gen_random_uuid(),
  user_id          uuid not null references auth.users(id) on delete cascade,
  song_id          uuid not null references public.songs(id) on delete cascade,
  started_at       timestamptz not null default now(),
  ms_played        integer not null default 0 check (ms_played >= 0),
  completed        boolean not null default false,
  source           text not null default 'browse'
                     check (source in ('search', 'browse', 'playlist', 'radio', 'offline')),
  client_platform  text check (client_platform is null or client_platform in ('ios', 'android', 'web'))
);
create index listening_history_user_idx on public.listening_history (user_id, started_at desc);

-- ---------------------------------------------------------------------------
-- Analytics. stream_events holds no user identifiers, so artists and admins
-- cannot identify listeners. Only the service role writes here.
-- ---------------------------------------------------------------------------
create table public.stream_events (
  id            bigint generated always as identity primary key,
  song_id       uuid not null references public.songs(id) on delete cascade,
  country_code  char(2) references public.countries(iso_alpha2),
  started_at    timestamptz not null default now(),
  qualified     boolean not null default false,
  session_hash  text not null check (session_hash ~ '^[a-f0-9]{64}$')
);
create index stream_events_song_time_idx on public.stream_events (song_id, started_at);
create index stream_events_country_time_idx on public.stream_events (country_code, started_at);

create table public.song_daily_stats (
  song_id            uuid not null references public.songs(id) on delete cascade,
  day                date not null,
  country_code       char(2) not null references public.countries(iso_alpha2),
  streams            integer not null default 0 check (streams >= 0),
  qualified_streams  integer not null default 0 check (qualified_streams >= 0),
  downloads          integer not null default 0 check (downloads >= 0),
  primary key (song_id, day, country_code)
);
create index song_daily_stats_country_day_idx on public.song_daily_stats (country_code, day);

-- Licence-limited offline downloads. Revocation takes effect at the next licence check.
create table public.downloads (
  id                   uuid primary key default gen_random_uuid(),
  user_id              uuid not null references auth.users(id) on delete cascade,
  song_id              uuid not null references public.songs(id) on delete cascade,
  device_id_hash       text check (device_id_hash is null or device_id_hash ~ '^[a-f0-9]{64}$'),
  licence_issued_at    timestamptz not null default now(),
  licence_expires_at   timestamptz not null,
  revoked_at           timestamptz,
  last_verified_at     timestamptz,
  constraint downloads_expiry_after_issue check (licence_expires_at > licence_issued_at)
);
create index downloads_user_song_idx on public.downloads (user_id, song_id);

-- ---------------------------------------------------------------------------
-- Featured slots: editorial placement, optionally scoped by country or language.
-- ---------------------------------------------------------------------------
create table public.featured_slots (
  id                   uuid primary key default gen_random_uuid(),
  kind                 text not null check (kind in ('artist', 'album', 'song', 'playlist')),
  target_id            uuid not null,
  country_code         char(2) references public.countries(iso_alpha2),
  language_iso_639_3   char(3) references public.languages(iso_639_3),
  starts_at            timestamptz not null,
  ends_at              timestamptz not null,
  priority             integer not null default 0,
  created_by           uuid references auth.users(id),
  created_at           timestamptz not null default now(),
  constraint featured_window_ordered check (ends_at > starts_at)
);
create index featured_slots_window_idx on public.featured_slots (starts_at, ends_at);
