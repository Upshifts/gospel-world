// Listener playback and transcoding links. Holds the Backblaze B2 key as Cloudflare
// secrets (B2_KEY_ID, B2_APP_KEY). It never stores a key in code.
//   GET  /, /app.js, /icon-512.png      listener app (services/listener-web), pinned by commit and hash
//   GET  /studio, /studio.js            pages for artists, labels and rights admins (services/studio-web)
//   GET  /health                         storage configuration status
//   GET  /catalogue                      songs cleared for the listener's country
//   GET  /play?song_id=                  licence-checked, 5-minute playback link
//   POST /offline                        the phone's offline account and licences, with its country signed here
//   POST /heard                          { ticket, ms }: a play that was listened to
//   POST /job/links                      5-minute upload links for admins running transcodes

const enc = new TextEncoder();
const hex = (buf: ArrayBuffer | Uint8Array) => [...new Uint8Array(buf as ArrayBuffer)].map((b) => b.toString(16).padStart(2, "0")).join("");
const hmac = async (key: string | Uint8Array, msg: string) => {
  const k = await crypto.subtle.importKey("raw", (typeof key === "string" ? enc.encode(key) : key) as BufferSource, { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  return new Uint8Array(await crypto.subtle.sign("HMAC", k, enc.encode(msg)));
};
const sha256hex = async (s: string) => hex(await crypto.subtle.digest("SHA-256", enc.encode(s)));
const uri = (s: string) => encodeURIComponent(s).replace(/[!'()*]/g, (c) => "%" + c.charCodeAt(0).toString(16).toUpperCase());

interface Env {
  B2_KEY_ID?: string;
  B2_APP_KEY?: string;
  B2_ENDPOINT_HOST: string;
  B2_REGION: string;
  B2_BUCKET: string;
  SUPABASE_URL: string;
}

const sealFrom = async (env: Env, said: string) => { if (!env.B2_APP_KEY) throw new Error("no key"); return hex(await hmac(await hmac(env.B2_APP_KEY, "barak-from"), said)); };

// AWS Signature Version 4, query-string form, for Backblaze's S3-compatible API.
async function presign(env: Env, method: "GET" | "PUT", key: string, seconds: number): Promise<string> {
  if (!env.B2_KEY_ID || !env.B2_APP_KEY) throw new Error("storage keys not set");
  const host = env.B2_ENDPOINT_HOST, region = env.B2_REGION;
  const amzDate = new Date().toISOString().replace(/[:-]|\.\d{3}/g, "");
  const date = amzDate.slice(0, 8);
  const scope = date + "/" + region + "/s3/aws4_request";
  const path = "/" + env.B2_BUCKET + "/" + key.split("/").map(uri).join("/");
  const params: [string, string][] = [
    ["X-Amz-Algorithm", "AWS4-HMAC-SHA256"],
    ["X-Amz-Credential", env.B2_KEY_ID + "/" + scope],
    ["X-Amz-Date", amzDate],
    ["X-Amz-Expires", String(seconds)],
    ["X-Amz-SignedHeaders", "host"],
  ].sort((a, b) => (a[0] < b[0] ? -1 : 1)) as [string, string][];
  const query = params.map(([k, v]) => uri(k) + "=" + uri(v)).join("&");
  const canonical = [method, path, query, "host:" + host, "", "host", "UNSIGNED-PAYLOAD"].join("\n");
  const toSign = ["AWS4-HMAC-SHA256", amzDate, scope, await sha256hex(canonical)].join("\n");
  let k = await hmac("AWS4" + env.B2_APP_KEY, date);
  k = await hmac(k, region); k = await hmac(k, "s3"); k = await hmac(k, "aws4_request");
  return "https://" + host + path + "?" + query + "&X-Amz-Signature=" + hex(await hmac(k, toSign));
}

// Where the listener is, as measured by Cloudflare. Nothing the app sends can change it.
// Tor and unknown addresses have no country, so only worldwide music plays there.
const countryOf = (request: Request): string => {
  const c = (request as Request & { cf?: { country?: string } }).cf?.country ?? "";
  return /^[A-Z]{2}$/.test(c) && c !== "XX" && c !== "T1" ? c : "";
};
const PUBLISHABLE = "sb_publishable_w31EyRObAzu-qrtzmCEPdQ_wsYQTOwB"; // safe in clients
const CATALOGUE = "select=id,title,track_no,disc_no,duration_ms,published_at,keepable,artist:artists!songs_primary_artist_id_fkey(id,stage_name,country_code),album:albums(id,title,release_type,release_date)&order=published_at.desc.nullslast,id&limit=1000";

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const cors = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Methods": "GET, POST, OPTIONS", "Access-Control-Allow-Headers": "content-type, authorization, apikey" };
const json = (status: number, body: unknown) => new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json", "Cache-Control": "no-store" } });

// The listener app's files live in this repo. Each is pinned to a commit and checked against its
// SHA-256 before it is served, so nothing but the reviewed file can ever reach a listener.
const APP_COMMIT = "93a91282009e57c0058bcfb4065b4c50d7d51408";
const FILES: Record<string, [path: string, sha256: string, type: string]> = {
  "/": ["services/listener-web/index.html", "a6241cfee0d19a77557c593e4d13aea88da48e70e10cc3c6876a8cfc37a5cbe6", "text/html; charset=utf-8"],
  "/app.js": ["services/listener-web/app.js", "16b35fe9cbe6420a8ebeef0d8e1e9f1af11fc05dc6bb05789be8ff15f8bb4e41", "application/javascript; charset=utf-8"],
  "/studio": ["services/studio-web/studio.html", "ac426a3492ef3f3762f220a33f1014d783c2ac4fe12ba483f6e9ad4e0c52b220", "text/html; charset=utf-8"],
  "/studio.js": ["services/studio-web/studio.js", "b76c3ae195ff68b4e4974a53a016c50ef381bfde3971338a16564c65be49d4d8", "application/javascript; charset=utf-8"],
  "/icon-512.png": ["services/listener-web/icon-512.png", "7ff922130eb8d5f5bb95b8c459f08f7e6daafb8ea001001bd2f6eecc78dfa536", "image/png"],
  "/icon-full.png": ["services/listener-web/icon-full.png", "77ed85eb1cd9789290d4d2f9ad9e4aac005d19e0a32c66bcdf788951bd3c7ae8", "image/png"],
};
const SOURCES = ["https://cdn.jsdelivr.net/gh/Upshifts/gospel-world@", "https://raw.githubusercontent.com/Upshifts/gospel-world/"];
const kept = new Map<string, ArrayBuffer>();
const MANIFEST = { id: "/", name: "Barak: Praise & Worship", short_name: "Barak", start_url: "/", scope: "/", display: "standalone", background_color: "#06041a", theme_color: "#06041a", icons: [{ src: "/icon-512.png", sizes: "512x512", type: "image/png" }, { src: "/icon-full.png", sizes: "512x512", type: "image/png", purpose: "maskable" }] };
// Network first; the saved copy is only used when the phone is offline. Music is never stored.
const SW = `var C="barak-shell-1",F=["/","/app.js","/icon-512.png"];
self.addEventListener("install",function(e){self.skipWaiting();e.waitUntil(caches.open(C).then(function(c){return c.addAll(F)}))});
self.addEventListener("activate",function(e){e.waitUntil(caches.keys().then(function(k){return Promise.all(k.map(function(x){return x===C?0:caches.delete(x)}))}).then(function(){return self.clients.claim()}))});
self.addEventListener("fetch",function(e){var u=new URL(e.request.url);if(e.request.method!=="GET"||u.origin!==location.origin||F.indexOf(u.pathname)<0)return;
e.respondWith(fetch(e.request).then(function(r){if(r.ok){var x=r.clone();e.waitUntil(caches.open(C).then(function(c){return c.put(u.pathname,x)}))}return r}).catch(function(){return caches.match(u.pathname)}))});`;
// Signing certificates of the Android app. A match lets it open without a browser address bar.
const ANDROID_CERTS = [
  "55:C0:A3:2F:3A:56:A9:AF:86:CA:68:85:5C:27:13:17:38:31:88:BB:78:A3:8F:FC:E2:CE:76:EB:1B:F7:4A:6E",
  "A3:6B:45:C9:22:44:89:CB:15:32:71:B5:79:CD:7B:D7:BF:57:0C:21:4B:29:62:59:D1:D4:FB:86:D1:FB:96:75",
];
const ASSETLINKS = [{ relation: ["delegate_permission/common.handle_all_urls"], target: { namespace: "android_app", package_name: "org.upshifts.gospelworld", sha256_cert_fingerprints: ANDROID_CERTS } }];

async function appFile(request: Request, env: Env, name: string, waitUntil: (p: Promise<unknown>) => void): Promise<Response> {
  const [path, sha, type] = FILES[name]!;
  const headers: Record<string, string> = {
    "Content-Type": type, "Cache-Control": "no-cache", ETag: '"' + sha + '"', "X-Content-Type-Options": "nosniff", "Referrer-Policy": "no-referrer",
    "Content-Security-Policy": `default-src 'none'; script-src 'self'; style-src 'unsafe-inline'; img-src 'self' data: blob:; connect-src 'self' ${env.SUPABASE_URL}; media-src blob: https://${env.B2_ENDPOINT_HOST}; manifest-src 'self'; worker-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'`,
  };
  if ((request.headers.get("if-none-match") ?? "").includes(sha)) return new Response(null, { status: 304, headers });
  const ready = kept.get(sha);
  if (ready) return new Response(ready, { headers });
  const cache = await caches.open("listener-app"), cacheKey = "https://listener-app.internal/" + sha;
  const hit = await cache.match(cacheKey);
  if (hit) { const b = await hit.arrayBuffer(); kept.set(sha, b); return new Response(b, { headers }); }
  for (const base of SOURCES) {
    const r = await fetch(base + APP_COMMIT + "/" + path).catch(() => null);
    if (!r?.ok) continue;
    const b = await r.arrayBuffer();
    if (hex(await crypto.subtle.digest("SHA-256", b)) !== sha) continue;
    kept.set(sha, b);
    waitUntil(cache.put(cacheKey, new Response(b, { headers: { "Cache-Control": "public, max-age=31536000" } })));
    return new Response(b, { headers });
  }
  return new Response("The app is briefly unavailable. Please try again.", { status: 503, headers: { "Retry-After": "10" } });
}
const text = (type: string, body: string) => new Response(body, { headers: { "Content-Type": type, "Cache-Control": "no-cache", "X-Content-Type-Options": "nosniff" } });

export default {
  async fetch(request: Request, env: Env, ctx: { waitUntil(p: Promise<unknown>): void }): Promise<Response> {
    const url = new URL(request.url);
    if (request.method === "OPTIONS") return new Response(null, { status: 204, headers: cors });

    if (request.method === "GET" || request.method === "HEAD") {
      if (Object.hasOwn(FILES, url.pathname)) return appFile(request, env, url.pathname, (p) => ctx.waitUntil(p));
      if (url.pathname === "/manifest.json") return text("application/manifest+json", JSON.stringify(MANIFEST));
      if (url.pathname === "/sw.js") return text("application/javascript; charset=utf-8", SW);
      if (url.pathname === "/.well-known/assetlinks.json") return text("application/json", JSON.stringify(ASSETLINKS));
    }

    if (url.pathname === "/health") {
      const ready = Boolean(env.B2_KEY_ID && env.B2_APP_KEY && env.B2_ENDPOINT_HOST && env.B2_REGION);
      return json(200, { ok: true, storage_configured: ready });
    }

    if (url.pathname === "/catalogue" && request.method === "GET") {
      const country = countryOf(request);
      const r = await fetch(env.SUPABASE_URL + "/rest/v1/rpc/catalogue?" + "p_country=" + (country || "ZZ") + "&" + CATALOGUE, { headers: { apikey: PUBLISHABLE } });
      if (!r.ok) return json(502, { error: "catalogue unavailable" });
      return new Response(r.body, { headers: { ...cors, "Content-Type": "application/json", "Cache-Control": "private, max-age=60", "X-Listener-Country": country || "unknown" } });
    }

    if (url.pathname === "/play" && request.method === "GET") {
      const songId = url.searchParams.get("song_id") ?? "";
      const country = countryOf(request);
      if (!UUID.test(songId)) return json(400, { error: "song_id must be a UUID" });
      const qs = new URLSearchParams({ song_id: songId });
      if (country) qs.set("country", country);
      const r = await fetch(env.SUPABASE_URL + "/functions/v1/play-key?" + qs.toString());
      if (!r.ok) return json(r.status, await r.json().catch(() => ({ error: "not available" })));
      const { key } = (await r.json()) as { key: string };
      // One ticket for one play, saying what was opened, where and when. Without it no play is counted.
      const said = `${country}|${songId.toLowerCase()}|${crypto.randomUUID()}|${Date.now()}`;
      return json(200, { url: await presign(env, "GET", key, 300), expires_in: 300, ticket: said + "|" + (await sealFrom(env, "play|" + said)) });
    }

    // The offline service cannot see where a phone is, so this server tells it, signed, and confirms its own signature when asked.
    if (url.pathname === "/offline" && request.method === "POST") {
      const body = await request.arrayBuffer();
      if (body.byteLength > 400_000) return json(413, { error: "size" });
      const said = `${countryOf(request) || ""}|${request.headers.get("cf-connecting-ip") || "unknown"}|${Date.now() + 60_000}`;
      const r = await fetch(env.SUPABASE_URL + "/functions/v1/offline", { method: "POST", headers: { "Content-Type": "application/json", "X-Barak-From": said + "|" + (await sealFrom(env, said)) }, body });
      return new Response(r.body, { status: r.status, headers: { "Content-Type": "application/json", "Cache-Control": "no-store" } });
    }
    // A play that was really listened to. The ticket proves the song and the start; the database decides if it counts.
    if (url.pathname === "/heard" && request.method === "POST") {
      const b = (await request.json().catch(() => null)) as { ticket?: unknown; ms?: unknown } | null, ms = Math.round(Number(b?.ms));
      const m = /^(([A-Z]{0,2})\|([0-9a-f-]{36})\|([0-9a-f-]{36})\|(\d{13}))\|([0-9a-f]{64})$/.exec(String(b?.ticket ?? ""));
      if (!m || !(ms >= 0 && ms < 86_400_000)) return json(400, { error: "ticket" });
      const [a, c] = await Promise.all([sha256hex(m[6]!), sealFrom(env, "play|" + m[1]).then(sha256hex)]);
      if (a !== c) return json(400, { error: "ticket" });
      // Tells repeats apart for a day. The address itself is never stored.
      const who = await sealFrom(env, ["who", new Date().toISOString().slice(0, 10), request.headers.get("cf-connecting-ip") ?? "", request.headers.get("user-agent") ?? ""].join("|"));
      const said = `${m[2]}|-|${Date.now() + 60_000}|${m[3]}|${m[4]}|${m[5]}|${ms}|${who}`;
      const r = await fetch(env.SUPABASE_URL + "/functions/v1/heard", { method: "POST", headers: { "X-Barak-From": said + "|" + (await sealFrom(env, said)) } });
      return json(r.ok ? 200 : 503, r.ok ? { ok: true } : { error: "later" });
    }
    if (url.pathname === "/offline/from" && request.method === "POST") {
      const said = (await request.text()).slice(0, 400), at = said.lastIndexOf("|"), what = said.slice(0, at);
      const [a, b] = await Promise.all([sha256hex(said.slice(at + 1)), sealFrom(env, what).then(sha256hex)]);
      return json(200, { ok: a === b && Number(what.split("|")[2]) > Date.now() });
    }

    if (url.pathname === "/job/links" && request.method === "POST") {
      const check = await fetch(env.SUPABASE_URL + "/functions/v1/transcode-api", {
        method: "POST",
        headers: { Authorization: request.headers.get("authorization") ?? "", "Content-Type": "application/json" },
        body: JSON.stringify({ action: "verify" }),
      });
      if (!check.ok) return json(check.status, { error: "admins only" });
      const body = (await request.json().catch(() => null)) as { song_id?: string; variants?: string[] } | null;
      if (!body || !UUID.test(body.song_id ?? "") || !Array.isArray(body.variants) || body.variants.length === 0 || body.variants.length > 4) {
        return json(400, { error: "song_id and 1-4 variants required" });
      }
      const links: Record<string, { key: string; upload_url: string }> = {};
      for (const name of body.variants) {
        if (!/^[a-z0-9_]{1,32}$/.test(name)) return json(400, { error: "bad variant name" });
        const key = "songs/" + body.song_id + "/" + name + ".m4a";
        links[name] = { key, upload_url: await presign(env, "PUT", key, 900) };
      }
      return json(200, { links });
    }

    return json(404, { error: "not found" });
  },
};
