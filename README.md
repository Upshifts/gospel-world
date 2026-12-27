# GOSPEL WORLD (provisional project name)

International Gospel music streaming platform. Name is provisional and not trademark-cleared. Use as an internal identifier only.

## Layout

| Path | Contents | Status |
|---|---|---|
| `apps/listener` | Listener mobile app (Expo) | Placeholder (M6) |
| `apps/artist-portal` | Artist web portal | Placeholder (M4) |
| `apps/admin` | Administration dashboard | Placeholder (M5) |
| `packages/shared` | Shared constants and types mirroring DB enums | Implemented (M0) |
| `supabase/` | Migrations, RLS tests, Edge Functions | Placeholder (M1) |
| `workers/media-gateway` | Cloudflare Worker: secure audio delivery | Placeholder (M3) |
| `services/transcoder` | FFmpeg transcoding service | Placeholder (M3) |
| `docs/` | Architecture and decision records | Phase 1 document |

## Requirements

- Node.js 22 or later
- npm 10 or later

## Getting started

```bash
npm ci
npm run ci          # typecheck + tests
```

Copy `.env.example` to `.env` for local work. Never commit `.env`.

## Rules

- No fake or demonstration music. No copyrighted assets in the repository.
- Client apps receive only `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY`. Every other secret stays server-side.
- Nothing is marked complete until it has been tested against the real staging backend.
- The final owning legal entity is not yet confirmed. `PROJECT_OWNER_NAME` is a placeholder.

## Documents

- [Phase 1 architecture](docs/GOSPEL_WORLD_Phase1_Architecture.md)
