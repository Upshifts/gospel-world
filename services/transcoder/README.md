# services/transcoder

M3 · Audio processing service: checks an uploaded original, transcodes it, and stores the streaming variants.

## What it does

1. Reads the original from the quarantine bucket.
2. Refuses it if it is empty, too large, not audio, contains video, or is longer than the maximum.
3. Measures integrated loudness (EBU R128) with FFmpeg.
4. Transcodes two AAC variants (256 kbps and 96 kbps, MP4 container) and writes them to the published bucket, each with its SHA-256 hash.

The original master is never written to the published bucket.

## Storage

The code talks to any S3-compatible store. Cloudflare R2 uses the same API.

| Variable | Purpose |
|---|---|
| `S3_ENDPOINT` | Omit for AWS. R2: `https://<account_id>.r2.cloudflarestorage.com` |
| `S3_REGION` | Defaults to `us-east-1` |
| `S3_ACCESS_KEY_ID` / `S3_SECRET_ACCESS_KEY` | Server-only. Never in the client apps or the repository. |

During development the tests use `s3rver`, a free local server, so no cloud account or payment is needed.

## Commands

```
npm run build -w @gospel-world/transcoder
npm test -w @gospel-world/transcoder     # 7 tests, local storage, generated test tone
```

The test audio is a generated sine tone. It is a test signal, not music.

## Requirements

- FFmpeg and ffprobe on the PATH (FFmpeg 6.x tested).

## Not yet built

- The upload-URL Edge Function that issues quarantine uploads.
- Writing the results to `song_media` in the database.
- The Cloudflare R2 buckets and the Worker audio gateway (waiting on R2 being enabled).
- A container image for deployment.
