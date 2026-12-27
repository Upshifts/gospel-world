# GOSPEL WORLD: Phase 1 Document

Analysis, architecture, database schema, cloud infrastructure, external accounts and milestones.

No application code is included in this phase. The brief (section 8) asks for analysis and design before any module is built, and every later module should be built and tested against the actual backend before it is described as complete.

---

## 1. Analysis

### 1.1 What the brief asks for

Three interconnected systems on one shared backend:

| System | Users | Core job |
|---|---|---|
| Listener app | Listeners worldwide | Discover, stream, download (licence-limited), organise |
| Artist portal | Artists, labels, rights holders | Register, submit music and artwork, declare rights, see stats |
| Admin dashboard | Platform staff | Verify rights, approve or reject, feature content, handle copyright complaints, see analytics |

### 1.2 The hardest problems, in order of risk

1. **Music rights.** The platform can only publish a recording when its rights record says it may be streamed, downloaded offline, and shown in the territory. Rights are the product's legal foundation, so enforcement belongs in the database, not only in the interface.
2. **Offline downloads under licence restrictions.** On-device content cannot be made fully uncopyable. The design can enforce expiry, revocation at the next licence check, and encryption at rest. It cannot stop a determined user from extracting audio from their own device. Labels and artists must be told this plainly before they grant offline rights.
3. **Territory restrictions.** Every stream request must be checked against the user's country and the licence's territories and validity dates, on the server.
4. **Global scale with low bandwidth.** Many listeners in the target markets use mobile data and entry-level Android devices. Audio must stream adaptively, cache well, and fail gracefully on poor connections.
5. **Three apps sharing one data model.** Status changes such as "submitted", "approved" and "published" must mean the same thing in all three apps.

### 1.3 Implicit requirements from the brief

- Support for many languages and scripts, not only English: names, bios and search must work in Yoruba, Shona, Portuguese, Korean and others.
- Gospel traditions as a hierarchy (for example Gospel > Gospel Highlife), not a flat list.
- Artists and listeners of every faith background are data subjects. Listening data can reveal religious belief, so it needs the strictest handling.
- The brief lists "Lyrics where authorised", which needs a licence flag per song.

---

## 2. Reference screenshots: what to take and what to leave

The attached screenshots are visual references. They are not specifications.

**Listener app (dark "Browse" screen and now-playing screen)**
- Take: a dark-first theme, large artwork tiles in horizontal carousels, a clear tab bar (Popular, Artists, Favourites, Albums, Downloads), a full-screen now-playing view with the artwork as the hero, and playback controls for shuffle, previous, play/pause, next and repeat.
- Improve: the grey secondary text on dark backgrounds looks low-contrast in the screenshot and needs checking against WCAG AA (4.5:1 for body text). Use the dominant colour extracted from each album's artwork to tint the now-playing background. This gives the "premium" feel the brief asks for without generic templates.
- Scope question: the screenshot includes a **Podcasts** tab. Podcasts are not in the brief. I have not planned them.
- Warning: the screenshot shows real, named artists and their photographs. Do not use those artists, titles or images as seed data. Section 7.3 of the brief forbids demonstration music presented as catalogue content.

**Artist analytics dashboard (dark, with pink/teal gradient accents)**
- Take: the layout idea for artist stats (headline numbers, top playlists or tracks, a country breakdown with bars, a simple trend line, and donut charts for demographics).
- Do not copy: the dashboard shows Spotify streams, YouTube views, Instagram followers and Facebook followers. The platform must not scrape or pull third-party metrics without an official API agreement and the artist's permission. Our artist analytics should only show data from our own platform. External figures can be added later through official APIs with consent.
- Privacy: the "Gender ratio" donut needs listener gender, which we should not collect. Use country and opt-in age band instead, and suppress any breakdown with fewer than a set minimum number of listeners (for example 20) so that individuals cannot be identified.

**Generic SaaS dashboard ("NexaCore", purple/cyan on navy)**
- This is a generic template look. The brief says to avoid generic templates. Use it only as a reference for admin layout and information density, not for styling.

---

## 3. Technology decisions

### 3.1 Kept as specified

| Technology | Role | Notes |
|---|---|---|
| React Native + Expo | Listener app (iOS and Android) | Use Expo Router and EAS Build. |
| Supabase | Auth, PostgreSQL, Edge Functions, scheduled jobs (pg_cron) | Row Level Security (RLS) on every table in the public schema. |
| Cloudflare R2 | Audio and artwork storage | Audio buckets are private. Artwork is served through the CDN. |
| Cloudflare CDN | Artwork and static asset delivery | Audio is never cached publicly (see 3.2). |
| GitHub | Source control, CI (GitHub Actions) | Monorepo. |

### 3.2 Additions proposed (per section 2 of the brief, these need your approval before I implement them)

**A. Cloudflare Worker "media gateway" (recommended, required for secure audio).**
- Why: R2 can serve objects directly, but direct links cannot check the user's entitlement, territory, licence expiry or revocation at playback time. The Worker checks a short-lived token on each request, then streams the object from R2 with HTTP Range support, which seeking and background playback depend on.
- Why not Supabase Storage for audio: the brief specifies R2, and R2 has no egress fees, which matters at this scale.

**B. Admin and artist portal as a separate web application (recommended).**
- Options: (1) React + Vite single-page app on Cloudflare Pages, or (2) Expo Router with web output, sharing the listener's codebase.
- Recommendation: option 1. Admin review and artist uploads need dense tables, multi-file upload and keyboard-driven workflows, which mobile-first code handles poorly. Shared TypeScript types live in a common package, so the schema contract is still shared.

**C. Transcoding worker (needed by milestone M3).**
- Why: uploaded files arrive in many formats and qualities. The platform must normalise them, check them, measure loudness and create streaming variants. This needs FFmpeg, which cannot run inside a Supabase Edge Function or a standard Worker.
- Options: a containerised FFmpeg job on a managed container service (for example Fly.io, Railway, or AWS Fargate). The choice is made at M3 based on cost and region.

### 3.3 Decisions I still need from you

- Whether v1 is free only or includes a paid subscription. Subscriptions change how offline downloads are licensed and billed. Payment provider choice depends on this.
- Whether the admin and artist portal is web-only (recommended) or also an app.
- Whether Podcasts are in scope.

---

## 4. Architecture

### 4.1 System diagram

```
                       ┌──────────────────────────────────────────────┐
                       │                 CLIENTS                      │
                       │                                              │
   Listener app        │  Artist portal (web)     Admin dashboard     │
   Expo / RN           │  Cloudflare Pages        Cloudflare Pages    │
   iOS + Android       │                                              │
        │              └──────────────┬───────────────────┬───────────┘
        │                             │                   │
        │  Supabase JS client         │                   │
        │  (anon key + user JWT)      │                   │
        ▼                             ▼                   ▼
┌─────────────────────────────────────────────────────────────────────┐
│                         SUPABASE                                    │
│  Auth (email, Apple, Google)  │  PostgreSQL (RLS, triggers, RPC)    │
│  Edge Functions: issue-upload-url, issue-stream-token,              │
│                  issue-licence-token, submission-workflow,          │
│                  copyright-intake, push-notify, stats-ingest         │
│  pg_cron: daily stats rollups, licence expiry sweeps                │
└───────────────┬───────────────────────────────┬─────────────────────┘
                │ signed short-lived tokens     │ service role only
                ▼                               ▼
┌──────────────────────────────┐   ┌──────────────────────────────────┐
│ CLOUDFLARE                   │   │ TRANSCODING WORKER (container)   │
│  Worker: media-gateway       │   │  ffprobe / FFmpeg                │
│   verifies token, Range GET  │   │  format + malware checks         │
│  R2 buckets:                 │◄──│  loudness, HLS/AAC variants      │
│   media-quarantine (private) │   │  writes to media-published       │
│   media-published (private)  │   └──────────────────────────────────┘
│   artwork (public via CDN)   │
│  Turnstile (bot protection)  │
│  WAF / rate limiting         │
└──────────────────────────────┘
```

### 4.2 Playback flow (listener)

1. The app requests `issue-stream-token` for a song.
2. The Edge Function checks, in the database, that the user is signed in, the song is published, the licence has `streaming_allowed = true`, the user's country is allowed by the territory rules, and the licence is inside its validity window.
3. It returns a token valid for 5 minutes, bound to the user and song ID.
4. The app plays from `media-gateway/…` with the token in the request. The Worker verifies the token, then streams from R2 with Range support.
5. The app reports `started`, `progress` and `completed` events to `stats-ingest`, which writes to `stream_events`. Events are batched every 30 seconds and sent in the background.

### 4.3 Offline download flow

1. The user taps Download. The app requests `issue-licence-token` for a song.
2. The Edge Function checks the same rules as playback, plus `offline_allowed = true`.
3. It returns an encrypted audio stream (or a signed URL to one) and a licence token valid for a fixed period (proposed 30 days).
4. The app stores the audio encrypted in its sandbox, with the key held in secure storage (`expo-secure-store`, which is only suitable for keys, not audio).
5. Whenever the device is online, the app renews the licence token. Revocation or expiry takes effect at the next check. The app must refuse playback once the licence has expired, and delete the file when the licence has been revoked.
6. Offline playback is blocked for any song whose licence expired while the device was offline.

### 4.4 Upload and approval flow (artist to published)

1. The artist creates a draft album and song submission in the portal.
2. The artist requests an upload URL from `issue-upload-url`. The function checks ownership, file size, and declared type, and returns presigned multipart URLs for the **quarantine** bucket only.
3. The artist uploads the audio, artwork and rights documents.
4. The transcoding worker checks the file's magic bytes against its declared type, runs a malware scan, decodes it with ffprobe, records duration and codec, measures loudness, creates streaming variants and a SHA-256 checksum, then moves the output to the **published** bucket and deletes the quarantine copy.
5. The submission moves to `in_review`. An admin checks the rights documents and the licence record, and listens to a sample.
6. The admin approves. The licence becomes `verified`, and the song becomes `published`. Both changes are written to the audit log in one transaction.
7. Database triggers refuse to publish a song whose licence is not verified, and refuse to publish a song with no licence at all.

### 4.5 Catalogue lifecycle (state machine)

```
Song:      draft ──► submitted ──► in_review ──► published ──► withdrawn
                         │             │                         ▲
                         ▼             ▼                         │
                  changes_requested   rejected            taken_down (copyright)

Licence:   pending ──► verified ──► expired
                 │         │
                 ▼         ▼
             rejected   revoked
```

A song is **publicly available only when** its status is `published` and it has at least one `verified` licence covering the requested territory and purpose. A `taken_down` song is removed from playback at the next token check, not only from listings.

---

## 5. Database schema

All tables live in the `public` schema. Each has RLS enabled. Each table below shows its key columns. Full column types and migrations are written in milestone M1.

### 5.1 Conventions

- Primary keys are `uuid` (generated with `gen_random_uuid()`), except reference tables keyed by ISO codes.
- Every table has `created_at timestamptz not null default now()`. Mutable tables also have `updated_at`, maintained by a trigger.
- Soft deletion (`deleted_at`) is used for user-owned content. Rights and audit records are never deleted.
- Text in several languages is stored as `jsonb` keyed by BCP-47 language tag (for example `{"en": "...", "yo": "..."}`).
- Search uses `pg_trgm` GIN indexes for fuzzy title and name matching, and `unaccent` so that diacritics do not block matches.

### 5.2 Reference data

| Table | Key columns | Notes |
|---|---|---|
| `countries` | `iso_alpha2 char(2) PK`, `name`, `region` | Seeded from an ISO 3166 list. |
| `languages` | `iso_639_3 char(3) PK`, `name`, `native_name`, `script` | Seeded from ISO 639-3. |
| `genres` | `id`, `slug unique`, `parent_id → genres`, `names jsonb` | Tradition and style hierarchy. Parent rows are curated by admins. |

### 5.3 Identity and roles

| Table | Key columns | Notes |
|---|---|---|
| `profiles` | `id uuid PK → auth.users`, `username unique`, `display_name`, `avatar_key`, `country_code → countries`, `preferred_language`, `deleted_at` | Users update their own row, except the columns that are reserved for the system. |
| `user_roles` | `user_id`, `role enum(listener, artist, moderator, admin)`, `granted_by`, `granted_at`, `PK(user_id, role)` | Only the service role or an admin function writes here. Clients can never insert a role for themselves. Admin checks read this table, never a client-supplied claim. |

### 5.4 Artists

| Table | Key columns | Notes |
|---|---|---|
| `artists` | `id`, `owner_profile_id unique null → profiles`, `slug unique`, `stage_name`, `country_code → countries`, `status enum(draft, pending, verified, suspended)`, `verified_at` | An artist can exist before someone claims them, so ownership is nullable. |
| `artist_profiles` | `artist_id PK → artists`, `bio jsonb`, `website`, `social_links jsonb`, `header_key`, `version int` | Public presentation. Kept separate so that identity and presentation can be controlled separately. |
| `artist_languages` | `artist_id`, `iso_639_3`, `PK(artist_id, iso_639_3)` | Languages an artist records or performs in. |
| `labels` | `id`, `name`, `country_code`, `owner_profile_id null` | Record labels and distributors. |

### 5.5 Catalogue

| Table | Key columns | Notes |
|---|---|---|
| `albums` | `id`, `primary_artist_id → artists`, `slug`, `title`, `release_type enum(album, ep, single, compilation)`, `release_date`, `label_id null`, `status` | Unique slug per artist. |
| `songs` | `id`, `album_id null → albums`, `track_no`, `disc_no`, `title`, `duration_ms`, `isrc unique null`, `language_iso_639_3`, `primary_artist_id → artists`, `status enum(draft, submitted, in_review, changes_requested, rejected, published, withdrawn, taken_down)`, `published_at` | ISRC is unique where present. |
| `song_media` | `song_id PK → songs`, `audio_quarantine_key`, `audio_published_key`, `sha256`, `codec`, `bitrate_kbps`, `loudness_lufs`, `variants jsonb` | **Storage keys are never readable by clients.** RLS denies all client access to this table. Only Edge Functions and the Worker read it. |
| `song_artists` | `song_id`, `artist_id`, `role enum(primary, featured, composer, producer, choir, ensemble, translator)`, `position`, `PK(song_id, artist_id, role)` | Supports features and collaborations. |
| `song_genres` | `song_id`, `genre_id`, `PK(song_id, genre_id)` | |
| `album_artwork` | `id`, `album_id`, `kind enum(cover, thumbnail)`, `key`, `width`, `height`, `sha256`, `licence_id → music_licences` | Artwork is copyrighted too. It needs its own rights declaration (see 6.3). |
| `lyrics` | `song_id`, `language_iso_639_3`, `body`, `licence_id → music_licences`, `status`, `PK(song_id, language_iso_639_3)` | Only inserted when the licence has `lyrics_allowed = true`, enforced by a constraint trigger. |

### 5.6 Rights (music_licences)

This table is the heart of the rights model. Every published song must have a verified row here.

| Column | Type | Meaning |
|---|---|---|
| `id` | uuid PK | |
| `song_id` | uuid null → songs | A licence attaches to a song. Album-wide licences are created per song in bulk. |
| `rights_holder_name` | text not null | Who owns the rights. |
| `rights_holder_type` | enum(artist, label, publisher, cc_author, public_domain, other) | |
| `permission_source` | enum(direct_artist_licence, label_agreement, creative_commons, public_domain) | How permission was given. |
| `cc_licence_code` | text null | For example `CC-BY-4.0`. Must be from an allowed list. Required when the permission source is `creative_commons`. |
| `document_key` | text (private) | The signed agreement or licence in private storage. |
| `streaming_allowed` | boolean not null | |
| `offline_allowed` | boolean not null | |
| `commercial_use_allowed` | boolean not null | Needed for any paid tier. |
| `lyrics_allowed` | boolean not null default false | |
| `worldwide` | boolean not null | |
| `territories` | char(2)[] | ISO alpha-2 codes where the licence applies (used when `worldwide = false`). |
| `excluded_territories` | char(2)[] | Territories removed even when `worldwide = true`. |
| `valid_from` | date not null | |
| `valid_until` | date null | Null means the licence has no end date. |
| `status` | enum(pending, verified, rejected, expired, revoked) | |
| `verified_by`, `verified_at` | | Set only by an admin function. |

**Constraints (enforced in the database):**
- `CHECK (worldwide OR cardinality(territories) > 0)`
- `CHECK (permission_source <> 'creative_commons' OR cc_licence_code IS NOT NULL)`
- `CHECK (valid_until IS NULL OR valid_until > valid_from)`
- `CHECK (offline_allowed = false OR streaming_allowed = true)`
- Trigger: a song cannot move to `published` unless a `verified` licence exists for it, with `streaming_allowed = true`.
- Trigger: a licence that is `expired` or `revoked` immediately moves its songs out of `published` and into `taken_down`, unless another verified licence still covers them.
- Trigger: `lyrics` rows cannot be inserted unless the linked licence has `lyrics_allowed = true`.

**Helper function:** `can_stream(song_id, country_code, purpose text, at timestamptz default now())` returns boolean. Purpose is `stream` or `offline`. It is `security definer`, and it is the only check used by the Edge Functions when issuing tokens.

### 5.7 Submissions and workflow

| Table | Key columns | Notes |
|---|---|---|
| `submissions` | `id`, `artist_id`, `submitted_by`, `kind enum(song, album)`, `album_id null`, `song_id null`, `status enum(draft, submitted, in_review, changes_requested, approved, rejected, withdrawn)`, `reviewer_id null`, `decided_at` | |
| `submission_events` | `id`, `submission_id`, `actor_id`, `event`, `note`, `created_at` | Append-only. Gives the artist a readable history. |

### 5.8 Copyright and moderation

| Table | Key columns | Notes |
|---|---|---|
| `copyright_reports` | `id`, `reporter_name`, `reporter_email`, `reporter_is_rights_holder bool`, `target_song_id null`, `target_album_id null`, `description`, `evidence_key`, `status enum(received, under_review, upheld, rejected, counter_notice, reinstated)`, `actioned_by`, `actioned_at` | Public intake through an Edge Function protected by Turnstile. |
| `takedown_actions` | `id`, `report_id`, `song_id`, `action enum(takedown, reinstate)`, `reason`, `actioned_by`, `created_at` | Every takedown and reinstatement is recorded. |
| `admin_audit_log` | `id`, `actor_id`, `action`, `entity`, `entity_id`, `before jsonb`, `after jsonb`, `created_at` | Append-only. Revoke UPDATE and DELETE from all roles. Admins have no client access to edit it. |

### 5.9 Listening, library and playback

| Table | Key columns | Notes |
|---|---|---|
| `playlists` | `id`, `owner_id → profiles`, `title`, `description`, `cover_key`, `visibility enum(private, unlisted, public)` | |
| `playlist_items` | `id`, `playlist_id`, `song_id`, `position`, `added_by`, `added_at`, `UNIQUE(playlist_id, position) DEFERRABLE` | Reordering runs in one transaction. |
| `favourite_songs` | `user_id`, `song_id`, `created_at`, `PK(user_id, song_id)` | |
| `follows` | `user_id`, `artist_id`, `created_at`, `PK(user_id, artist_id)` | |
| `listening_history` | `id`, `user_id`, `song_id`, `started_at`, `ms_played`, `completed bool`, `source enum(search, browse, playlist, radio, offline)`, `client_platform` | Visible and deletable by the user only. Stores **no** country or device identifiers beyond what the user needs. |
| `stream_events` | `id`, `song_id`, `country_code`, `started_at`, `qualified bool`, `session_hash` | Accounting record. Holds **no** user ID, so artists and admins cannot identify listeners. Used for royalty-level reporting. |
| `song_daily_stats` | `song_id`, `day`, `country_code`, `streams`, `qualified_streams`, `downloads`, `PK(song_id, day, country_code)` | Rolled up nightly from `stream_events` by pg_cron. Artist views read this table, never raw events. Suppressed when a country has fewer than 20 listeners. |
| `downloads` | `id`, `user_id`, `song_id`, `device_id_hash`, `licence_issued_at`, `licence_expires_at`, `revoked_at`, `last_verified_at` | |

### 5.10 Discovery

| Table | Key columns | Notes |
|---|---|---|
| `featured_slots` | `id`, `kind enum(artist, album, song, playlist)`, `target_id`, `country_code null`, `language_iso_639_3 null`, `starts_at`, `ends_at`, `priority`, `created_by` | Null country or language means global. |
| `recommendation_features` | `song_id PK`, `genre_ids`, `language`, `country`, `features jsonb`, `updated_at` | Derived table, filled after M9. Rule-based recommendations come first. |

### 5.11 Indexes (planned)

- `songs (status, published_at desc) WHERE status = 'published'` (partial index for the public catalogue).
- `songs (primary_artist_id)`, `albums (primary_artist_id)`, and a `song_artists (artist_id)` index for artist pages.
- GIN trigram indexes on `songs.title`, `albums.title`, `artists.stage_name`, `profiles.username`.
- `music_licences (song_id, status)` and GIN on `territories` and `excluded_territories`.
- `listening_history (user_id, started_at desc)`.
- `stream_events (song_id, started_at)` and `(country_code, started_at)`.
- `song_daily_stats (country_code, day)`.
- Every foreign key column has an index.

### 5.12 Public views

Clients never query base tables for catalogue content. They query views:

- `public_artists`: verified artists only, public columns only.
- `public_songs`: published songs joined to verified licences, without `song_media` keys.
- `public_albums`: albums with at least one published song.

Views run with `security_invoker` so that RLS still applies to the underlying tables.

---

## 6. Music rights model

### 6.1 Principles

1. The platform does not publish anything it cannot prove it has permission to publish.
2. Permission is evaluated per song, per purpose (stream or offline), per country, and per date.
3. Every decision is recorded: who verified, when, and on what document.
4. Takedowns act on playback, not just on listings.

### 6.2 Permission sources supported

- **Direct artist licence:** the artist owns the recording and grants the platform a non-exclusive licence for defined territories and purposes.
- **Record-label agreement:** the label grants the licence, usually for a term and with territory limits.
- **Creative Commons:** recordings under a CC licence. The licence code must be recorded and the attribution requirement shown in the app. Licences that prohibit commercial use cannot be used if a paid tier exists.
- **Public domain:** recordings where the copyright has expired or the work has been dedicated to the public domain. Eligibility differs by country, so the admin must record the basis for the claim.

### 6.3 Artwork and photographs

Album covers and artist photographs are also copyrighted. The rights record therefore applies to artwork and artist photos as well as audio. `album_artwork` carries its own `licence_id`. Artwork is only shown after its licence is verified.

### 6.4 Copyright complaints

- A public complaint form (rate-limited, Turnstile-protected) creates a `copyright_reports` row.
- The affected song can be taken down pending review.
- Counter-notices from the artist are recorded, and reinstatement is logged in `takedown_actions`.
- The platform needs a published takedown policy and a designated contact address before launch.

---

## 7. Security model

### 7.1 Authentication

- Supabase Auth with email and password (verified email required), Sign in with Apple and Sign in with Google.
- **Sign in with Apple is required on iOS** if any third-party social sign-in is offered.
- Account deletion is available inside the app and on the web. Both Apple and Google require it for apps that allow account creation.
- Session tokens are stored in secure storage on device. Refresh tokens are rotated.
- Admin and artist portals enforce MFA (Supabase TOTP) for `admin` and `moderator` roles.
- Rate limits on sign-up, password reset and OTP endpoints. Turnstile on public forms.

### 7.2 Authorisation

- RLS is enabled on every table. Each table has explicit policies. A table with RLS enabled and no policies denies everything, which is the intended default.
- Admin and moderator checks read `user_roles` inside security-definer functions with a fixed `search_path`.
- Clients cannot change `status`, `verified_at`, `role` or any column that represents a rights decision. Column-level grants enforce this.
- Edge Functions use the service role only where needed, and never return the service key or raw storage keys.

### 7.3 Audio protection

- Audio buckets are private. No public URLs exist for audio.
- Playback requires a short-lived token (5 minutes), checked on every range request.
- Offline files are encrypted at rest on device. Licence expiry and revocation are enforced at the next licence check.
- Watermarking of downloads per user is an option for later, to deter leaks. It must be disclosed in the privacy policy.

### 7.4 Secrets

- No secret keys in the Expo app bundle. Only the Supabase URL and the **anon** key are shipped to clients, and RLS is the security boundary.
- Server secrets live in Supabase secrets, Cloudflare Worker secrets and the transcoding service's secret store.
- GitHub Actions secrets for CI. Secret scanning and push protection enabled on the repository.

### 7.5 Data protection

- Listening history is visible only to the user. Artist and admin analytics use `stream_events` and `song_daily_stats`, which hold no user IDs.
- No gender collection. Age collected only as an optional band, if at all.
- Religion and faith are not collected as profile fields. Listening data is not used to infer them.
- Data residency and cross-border transfer rules should be reviewed for each launch market. Examples to check with counsel include the EU GDPR, Nigeria's Data Protection Act 2023, South Africa's POPIA, and Zimbabwe's Cyber and Data Protection Act. Supabase and Cloudflare regions should be chosen with this in mind.
- Logs avoid personal data. Sentry is configured to scrub email addresses and tokens.

### 7.6 Abuse and availability

- Cloudflare WAF and rate limiting on the Worker and the public endpoints.
- Upload size and type limits enforced before the presigned URL is issued.
- Malware scanning of uploads before they leave quarantine.

---

## 8. Cloud infrastructure requirements

### 8.1 Environments

| Environment | Purpose |
|---|---|
| Local | Supabase CLI running a local stack. Migrations and seed data run here first. |
| Staging | Separate Supabase project, separate R2 buckets, separate Worker. Test accounts only. Store test submissions only. |
| Production | Separate Supabase project (Pro plan or higher, for backups and point-in-time recovery). Separate R2 buckets. Custom domains. |

Staging and production never share a database, a bucket or a secret.

### 8.2 Supabase

- Projects: staging and production, in the same region as the main user base, or the closest supported region.
- Plan: production needs point-in-time recovery, daily backups, and log retention. Check current plan limits before launch.
- Enabled extensions: `pgcrypto`, `pg_trgm`, `unaccent`, `pg_cron`, `pgtap` (for RLS tests).
- Auth: email confirmation on, custom SMTP configured, Apple and Google providers configured, MFA enabled for admin roles.
- Edge Functions: `issue-upload-url`, `issue-stream-token`, `issue-licence-token`, `submission-workflow`, `copyright-intake`, `stats-ingest`, `push-notify`.
- Secrets: R2 credentials, Worker signing key, Turnstile secret, email API key.

### 8.3 Cloudflare

- **R2 buckets** (all private except artwork):
  - `gw-media-quarantine` (private, short-lifecycle, deletes after processing)
  - `gw-media-published` (private, read only through the Worker)
  - `gw-artwork` (public, served through the CDN, with a custom domain)
  - `gw-rights-documents` (private, admin-only access)
- **R2 API tokens:** scoped to individual buckets, with separate tokens for upload and read. Stored only in server secrets.
- **Worker `media-gateway`:** verifies the stream token, handles Range requests, sets `Cache-Control: private`, rate limits per user.
- **Pages projects:** artist portal and admin dashboard, with preview deployments per pull request.
- **Turnstile:** site keys for public forms and sign-up.
- **WAF and rate-limiting rules.**
- **Custom domains:** `api` or `media` subdomain for the Worker, `artwork` subdomain for artwork, and separate hostnames for the portal and admin.

### 8.4 Expo and mobile delivery

- Expo account with EAS Build and EAS Submit.
- EAS Update for over-the-air JavaScript fixes. Native changes require store releases.
- Native audio playback needs a development build (not Expo Go), because background playback and lock-screen controls need native modules.
- Push notifications: Expo Push, with FCM and APNs credentials managed through EAS.

### 8.5 Transcoding service

- Container with FFmpeg and ffprobe, a job queue (a Supabase table with a worker claiming rows, or Cloudflare Queues), and retry logic.
- Output: AAC streaming variants (lower and higher bitrate), loudness normalisation, a checksum, and a metadata record. Final format decided at M3 after testing on real uploads.
- Region close to the R2 bucket to avoid egress.

### 8.6 Observability

- Sentry for the mobile app, the web apps, Edge Functions and the transcoding service.
- Supabase logs and log drain for production.
- Uptime monitoring on the Worker, the Supabase API and the portal.
- Dashboards for playback errors, token-issue failures, upload failures and licence rejections.

### 8.7 Cost drivers to watch

- R2 storage and operations (Class A and B requests from Range streaming).
- Supabase database size and egress.
- Transcoding compute.
- Push notifications and transactional email volume.
- Store fees (see 9.1).

---

## 9. External accounts and configuration

### 9.1 Accounts you must create or confirm

| Account | Needed for | Notes |
|---|---|---|
| Apple Developer Program | iOS builds, TestFlight, App Store | Annual fee. Organisation enrolment requires a D-U-N-S number and legal entity. |
| Google Play Console | Android builds and Play Store | One-time fee. Organisation account recommended. Identity verification applies. |
| Expo (EAS) | Builds, updates, store submission | Paid tier likely needed for production build volume. |
| Supabase | Auth, database, functions | Production project on a paid plan. |
| Cloudflare | R2, Workers, Pages, Turnstile, DNS, CDN | Paid Workers plan likely needed. |
| GitHub | Source control and CI | Organisation with branch protection on `main`. |
| Sentry | Error tracking | |
| Transactional email (Resend or Postmark, for example) | Verification and password emails | Requires DNS records (SPF, DKIM, DMARC) on the sending domain. |
| Domain name(s) | App branding, portals, CDN | Register the domain for the working name before launch. |
| Container host for transcoding (Fly.io, Railway, or AWS) | Transcoding worker | Chosen at M3. |
| Payment provider (only if subscriptions are chosen) | Billing | Undecided. See 3.3. |

### 9.2 Things to check before naming the product

- **Trademark search for "GOSPEL WORLD"** in your launch markets and in the Apple and Google stores. A name conflict is expensive to fix after launch. Use a provisional name in code until this is cleared.
- **Store listing rules** for music apps, particularly for content that relates to licensing and offline use.

### 9.3 Configuration and secrets inventory

| Name | Where it lives | Exposed to clients? |
|---|---|---|
| `SUPABASE_URL` | Expo config, portal build | Yes (public) |
| `SUPABASE_ANON_KEY` | Expo config, portal build | Yes (public, RLS is the boundary) |
| `SUPABASE_SERVICE_ROLE_KEY` | Edge Function secrets, CI secrets | **Never** |
| `STREAM_TOKEN_SIGNING_KEY` | Edge Function and Worker secrets | **Never** |
| `R2_ACCESS_KEY_ID` / `R2_SECRET_ACCESS_KEY` | Edge Function and transcoder secrets | **Never** |
| `TURNSTILE_SECRET_KEY` | Edge Function secrets | **Never** |
| `TURNSTILE_SITE_KEY` | Web apps and Expo | Yes (public) |
| `SENTRY_DSN` | Each app | Yes (public by design) |
| `EMAIL_API_KEY` | Supabase SMTP config | **Never** |

No secret in this table is committed to the repository. `.env.example` files list the names only.

---

## 10. Legal and policy items (need counsel, not engineering)

These are not legal advice. A qualified lawyer should review each item before launch.

- Terms of service, including the limits of offline protection described in 2 and 4.3.
- Privacy policy, covering each launch market.
- Music licence agreement templates for direct artists, labels and CC recordings.
- Copyright takedown policy and designated contact.
- Artist payment and royalty terms (if payouts are part of the product).
- Age requirements and handling of children's data.
- Accessibility statement.

---

## 11. Milestones

Each milestone ends with: tests passing, the module connected to the real backend in staging, a written explanation of what is complete, and a written list of what is still missing. Nothing is marked complete before it has run.

| # | Milestone | Scope | Definition of done |
|---|---|---|---|
| M0 | Foundations | Monorepo layout (`apps/listener`, `apps/artist-portal`, `apps/admin`, `packages/shared`, `supabase/`, `workers/media-gateway`, `services/transcoder`, `docs/`). CI, linting, type checks, staging and production projects, env handling. | CI green on an empty app. Staging reachable. No secrets in the repo. |
| M1 | Database and rights core | All tables in section 5, migrations, RLS policies, rights triggers, `can_stream()`, reference seed data (countries, languages, genres). No music. | pgTAP tests prove that a non-verified licence cannot publish a song, that clients cannot read `song_media`, and that clients cannot self-assign roles. |
| M2 | Auth and profiles | Email and password with verification, Sign in with Apple, Sign in with Google, password reset, profile editing, account deletion. | Tested on a real device and a real staging project. Deletion removes personal data as described in the privacy policy. |
| M3 | Ingestion and media pipeline | Presigned upload to quarantine, format and malware checks, ffprobe, loudness, AAC variants, checksum, move to published, Worker with Range support and token checks. | Upload a real file, process it, stream it in the app, confirm a request without a token is rejected, and confirm a revoked licence blocks the next token. |
| M4 | Artist portal | Registration, artist profile, album and song submission, artwork upload, rights declarations, submission status history, first-party stats view. | Artist can complete a full submission end to end in staging. |
| M5 | Admin dashboard | Review queue, rights verification, approve and reject, publish, feature slots, user and artist management, copyright reports, takedowns, audit log view. | Admin approves a submission and the song plays in the listener app. Takedown stops playback within one token cycle. |
| M6 | Listener app: streaming | Discovery, search (with diacritic-insensitive matching), artist and album pages, streaming with background playback, lock-screen controls, queue, repeat and shuffle, error and loading states. | Playback continues with the screen off. Territory block tested with a test account in an excluded country setting. |
| M7 | Library | Playlists, favourites, follows, listening history (user-visible, deletable), profiles. | All actions persist and sync across two devices on one account. |
| M8 | Offline downloads | Encrypted storage, licence tokens, renewal, expiry and revocation handling, storage management screen. | Download, go offline, play, let the licence expire in a test, confirm playback is blocked. |
| M9 | Discovery and recommendations | Country and language browsing, genre hierarchy, rule-based "For You" and "Top Pick" (genre, language and follows), then `recommendation_features` for personalisation. | Recommendations explain their basis. Empty and sparse catalogue states handled. |
| M10 | Analytics | `stream_events` ingestion, nightly rollups, artist dashboard (own data only, with suppression), admin analytics. | Rollup totals reconcile with raw events for a test day. Suppression tested. |
| M11 | Lyrics, localisation, accessibility | Lyrics shown only where licensed. Interface translation framework. Accessibility pass (contrast, screen reader labels, tap targets, dynamic text sizes). | Accessibility checks pass on the main flows. Lyrics hidden for an unlicensed song. |
| M12 | Hardening and launch | Load test, security review, RLS review, penetration test (external), store submissions, beta with a small set of licensed artists. | Store approval, beta exit criteria met, incident response runbook written. |

### 11.1 What comes first

M0 to M2 can be built without any music. This lets us prove the rights model and the security boundary before we handle audio. I recommend starting there.

---

## 12. Open questions

1. Free only for v1, or a paid subscription? This changes offline downloads, billing and the commercial-use rules.
2. Is the admin and artist portal a web app (recommended), or do you want it in the mobile app too?
3. Is Podcasts in scope? It appears in the reference screenshot but not in the brief.
4. Which launch markets and languages should v1 cover?
5. Which rights sources will we have at launch: direct artist licences, label agreements, Creative Commons, public domain? Do we have any signed agreements yet?
6. Which legal entity and brand will own the store accounts and the domain?
7. Do you approve the two additions in section 3.2 (media gateway Worker, transcoding service)?
8. Can we confirm the trademark search for the working name before any public use?
