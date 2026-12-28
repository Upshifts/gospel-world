# Playback Worker

Deployed as `gospel-world-playback` on the Cloudflare account. Plain settings: `B2_ENDPOINT_HOST`,
`B2_REGION`, `B2_BUCKET`, `SUPABASE_URL`. Secrets (set in the Cloudflare dashboard, never in code):
`B2_KEY_ID`, `B2_APP_KEY`.

Deploy by uploading `src/index.ts` as an ES module with the bindings above. The `workers.dev` address
must be enabled for the script, or it returns error 1042.

## Listener app

The Worker serves `services/listener-web` (page and script) and the app icon. Each file is pinned to a
commit and a SHA-256 in `src/index.ts`, and is refused if the hash differs. To release a change: commit
the app files, update `APP_COMMIT` and the hashes, then redeploy the Worker.

`/.well-known/assetlinks.json` lists the Android signing certificates. They matter only to
versions 1.x, which opened the site in the browser. Version 2 is a native app. Released APKs are signed with the permanent key (the first fingerprint in
`ANDROID_CERTS`), which is never stored in this repo.
