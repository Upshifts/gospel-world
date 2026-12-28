# Playback Worker

Deployed as `gospel-world-playback` on the Cloudflare account. Plain settings: `B2_ENDPOINT_HOST`,
`B2_REGION`, `B2_BUCKET`, `SUPABASE_URL`. Secrets (set in the Cloudflare dashboard, never in code):
`B2_KEY_ID`, `B2_APP_KEY`.

Deploy by uploading `src/index.ts` as an ES module with the bindings above. The `workers.dev` address
must be enabled for the script, or it returns error 1042.
