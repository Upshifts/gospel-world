-- GOSPEL WORLD · M1 · Artists, albums, songs and media
-- Catalogue visibility is decided by the rights layer (0004), not here.

-- ---------------------------------------------------------------------------
-- Artists: identity and ownership. Ownership is nullable until claimed.
-- ---------------------------------------------------------------------------
create table public.artists (
  id                 uuid primary key default gen_random_uuid(),
  owner_profile_id   uuid unique references public.profiles(id) on delete set null,
  slug               text not null unique check (slug ~ '^[a-z0-9-]{1,80}$'),
  stage_name         text not null check (char_length(stage_name) between 1 and 120),
  country_code       char(2) references public.countries(iso_alpha2),
  status             text not null default 'draft'
                       check (status in ('draft', 'pending', 'verified', 'suspended')),
  verified_at        timestamptz,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  constraint artists_verified_has_timestamp
    check (status <> 'verified' or verified_at is not null)
);
create index artists_status_idx on public.artists (status);
create index artists_country_code_idx on public.artists (country_code);
create index artists_stage_name_trgm_idx on public.artists using gin (stage_name extensions.gin_trgm_ops);

create trigger artists_set_updated_at
  before update on public.artists
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Artist profiles: public presentation. Kept separate from identity.
-- bio is keyed by language tag so any language can be used.
-- ---------------------------------------------------------------------------
create table public.artist_profiles (
  artist_id     uuid primary key references public.artists(id) on delete cascade,
  bio           jsonb not null default '{}'::jsonb check (jsonb_typeof(bio) = 'object'),
  website       text check (website is null or website ~ '^https://'),
  social_links  jsonb not null default '{}'::jsonb check (jsonb_typeof(social_links) = 'object'),
  header_key    text,
  version       integer not null default 1,
  updated_at    timestamptz not null default now()
);

create trigger artist_profiles_set_updated_at
  before update on public.artist_profiles
  for each row execute function public.set_updated_at();

create table public.artist_languages (
  artist_id      uuid not null references public.artists(id) on delete cascade,
  iso_639_3      char(3) not null references public.languages(iso_639_3),
  primary key (artist_id, iso_639_3)
);

-- ---------------------------------------------------------------------------
-- Labels: record labels and distributors.
-- ---------------------------------------------------------------------------
create table public.labels (
  id                uuid primary key default gen_random_uuid(),
  name              text not null check (char_length(name) between 1 and 160),
  country_code      char(2) references public.countries(iso_alpha2),
  owner_profile_id  uuid references public.profiles(id) on delete set null,
  created_at        timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- Albums
-- ---------------------------------------------------------------------------
create table public.albums (
  id                 uuid primary key default gen_random_uuid(),
  primary_artist_id  uuid not null references public.artists(id) on delete restrict,
  label_id           uuid references public.labels(id) on delete set null,
  slug               text not null check (slug ~ '^[a-z0-9-]{1,120}$'),
  title              text not null check (char_length(title) between 1 and 200),
  release_type       text not null default 'album'
                       check (release_type in ('album', 'ep', 'single', 'compilation')),
  release_date       date,
  release_country    char(2) references public.countries(iso_alpha2),
  status             text not null default 'draft'
                       check (status in ('draft', 'submitted', 'in_review', 'changes_requested',
                                         'rejected', 'published', 'withdrawn', 'taken_down')),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  unique (primary_artist_id, slug)
);
create index albums_primary_artist_idx on public.albums (primary_artist_id);
create index albums_status_idx on public.albums (status);
create index albums_title_trgm_idx on public.albums using gin (title extensions.gin_trgm_ops);

create trigger albums_set_updated_at
  before update on public.albums
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Songs
-- ---------------------------------------------------------------------------
create table public.songs (
  id                 uuid primary key default gen_random_uuid(),
  album_id           uuid references public.albums(id) on delete restrict,
  primary_artist_id  uuid not null references public.artists(id) on delete restrict,
  track_no           integer check (track_no is null or track_no > 0),
  disc_no            integer not null default 1 check (disc_no > 0),
  title              text not null check (char_length(title) between 1 and 200),
  duration_ms        integer check (duration_ms is null or duration_ms > 0),
  isrc               text unique check (isrc is null or isrc ~ '^[A-Z]{2}[A-Z0-9]{3}[0-9]{7}$'),
  language_iso_639_3 char(3) references public.languages(iso_639_3),
  status             text not null default 'draft'
                       check (status in ('draft', 'submitted', 'in_review', 'changes_requested',
                                         'rejected', 'published', 'withdrawn', 'taken_down')),
  published_at       timestamptz,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  constraint songs_published_has_timestamp
    check (status <> 'published' or published_at is not null)
);
create index songs_album_idx on public.songs (album_id);
create index songs_primary_artist_idx on public.songs (primary_artist_id);
create index songs_language_idx on public.songs (language_iso_639_3);
create index songs_published_idx on public.songs (published_at desc) where status = 'published';
create index songs_title_trgm_idx on public.songs using gin (title extensions.gin_trgm_ops);

create trigger songs_set_updated_at
  before update on public.songs
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Song media: storage keys and file facts. Clients can never read this table.
-- ---------------------------------------------------------------------------
create table public.song_media (
  song_id               uuid primary key references public.songs(id) on delete cascade,
  audio_quarantine_key  text,
  audio_published_key   text,
  sha256                text check (sha256 is null or sha256 ~ '^[a-f0-9]{64}$'),
  codec                 text,
  bitrate_kbps          integer check (bitrate_kbps is null or bitrate_kbps > 0),
  loudness_lufs         numeric(5,2),
  variants              jsonb not null default '[]'::jsonb check (jsonb_typeof(variants) = 'array'),
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now()
);

create trigger song_media_set_updated_at
  before update on public.song_media
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Credits: features, producers, choirs and so on.
-- ---------------------------------------------------------------------------
create table public.song_artists (
  song_id    uuid not null references public.songs(id) on delete cascade,
  artist_id  uuid not null references public.artists(id) on delete cascade,
  role       text not null check (role in ('primary', 'featured', 'composer', 'producer',
                                           'choir', 'ensemble', 'translator')),
  position   integer not null default 0,
  primary key (song_id, artist_id, role)
);
create index song_artists_artist_idx on public.song_artists (artist_id);

create table public.song_genres (
  song_id   uuid not null references public.songs(id) on delete cascade,
  genre_id  uuid not null references public.genres(id) on delete restrict,
  primary key (song_id, genre_id)
);
create index song_genres_genre_idx on public.song_genres (genre_id);

-- ---------------------------------------------------------------------------
-- Artwork. Artwork is copyrighted and needs its own licence (see 0004).
-- ---------------------------------------------------------------------------
create table public.album_artwork (
  id          uuid primary key default gen_random_uuid(),
  album_id    uuid not null references public.albums(id) on delete cascade,
  kind        text not null check (kind in ('cover', 'thumbnail')),
  key         text not null,
  width       integer check (width is null or width > 0),
  height      integer check (height is null or height > 0),
  sha256      text check (sha256 is null or sha256 ~ '^[a-f0-9]{64}$'),
  created_at  timestamptz not null default now(),
  unique (album_id, kind)
);

-- ---------------------------------------------------------------------------
-- Lyrics. Insertion is gated by the licence in 0004.
-- ---------------------------------------------------------------------------
create table public.lyrics (
  song_id            uuid not null references public.songs(id) on delete cascade,
  language_iso_639_3 char(3) not null references public.languages(iso_639_3),
  body               text not null check (char_length(body) between 1 and 50000),
  licence_id         uuid not null,
  status             text not null default 'pending' check (status in ('pending', 'verified', 'removed')),
  created_at         timestamptz not null default now(),
  primary key (song_id, language_iso_639_3)
);
