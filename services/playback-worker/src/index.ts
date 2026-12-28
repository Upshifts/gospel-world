// Listener playback and transcoding links. Holds the Backblaze B2 key as Cloudflare
// secrets (B2_KEY_ID, B2_APP_KEY). It never stores a key in code.
//   GET  /, /app.js, /icon-512.png      listener app (services/listener-web), pinned by commit and hash
//   GET  /health                         storage configuration status
//   GET  /play?song_id=&country=         licence-checked, 5-minute playback link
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

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const cors = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Methods": "GET, POST, OPTIONS", "Access-Control-Allow-Headers": "content-type, authorization, apikey" };
const json = (status: number, body: unknown) => new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json", "Cache-Control": "no-store" } });

// The listener app's files live in this repo. Each is pinned to a commit and checked against its
// SHA-256 before it is served, so nothing but the reviewed file can ever reach a listener.
const APP_COMMIT = "1c94e3db212b4395b09ee42108a0b0e5c73e1b2e";
const FILES: Record<string, [path: string, sha256: string, type: string]> = {
  "/": ["services/listener-web/index.html", "cb569ebb06d514ecca376fcdfb52a6a32381b95618fd98e9f74af0684cbb3a91", "text/html; charset=utf-8"],
  "/app.js": ["services/listener-web/app.js", "5a626d7bd7cdf342f0f9a13903d412b3d804bd6c08f5bc4261f16eabd1b6f3a2", "application/javascript; charset=utf-8"],
  "/icon-512.png": ["android/icon-512.png", "437c0856acdc6e0e4d26ce2695bac3844d8c5368585de40d4a98024b78d90a2d", "image/png"],
};
const SOURCES = ["https://cdn.jsdelivr.net/gh/Upshifts/gospel-world@", "https://raw.githubusercontent.com/Upshifts/gospel-world/"];
const kept = new Map<string, ArrayBuffer>();
const ICON = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512"><rect width="512" height="512" rx="96" fill="#0f1115"/><circle cx="256" cy="256" r="150" fill="#8b7cf6"/><path d="M220 186v140a40 40 0 1 0 24 36V226l80-18v86a40 40 0 1 0 24 36V180z" fill="#fff"/></svg>`;
const MANIFEST = { name: "GOSPEL WORLD", short_name: "Gospel World", start_url: "/", scope: "/", display: "standalone", background_color: "#0f1115", theme_color: "#0f1115", icons: [{ src: "/icon-512.png", sizes: "512x512", type: "image/png" }, { src: "/icon.svg", sizes: "any", type: "image/svg+xml" }] };
// Network first; the saved copy is only used when the phone is offline. Music is never stored.
const SW = `var C="gw-shell-2",F=["/","/app.js","/icon.svg"];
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
      if (url.pathname === "/icon.svg") return text("image/svg+xml", ICON);
      if (url.pathname === "/.well-known/assetlinks.json") return text("application/json", JSON.stringify(ASSETLINKS));
    }

    if (url.pathname === "/health") {
      const ready = Boolean(env.B2_KEY_ID && env.B2_APP_KEY && env.B2_ENDPOINT_HOST && env.B2_REGION);
      return json(200, { ok: true, storage_configured: ready });
    }

    if (url.pathname === "/play" && request.method === "GET") {
      const songId = url.searchParams.get("song_id") ?? "";
      const country = url.searchParams.get("country") ?? "";
      if (!UUID.test(songId)) return json(400, { error: "song_id must be a UUID" });
      const qs = new URLSearchParams({ song_id: songId });
      if (country) qs.set("country", country);
      const r = await fetch(env.SUPABASE_URL + "/functions/v1/play-key?" + qs.toString());
      if (!r.ok) return json(r.status, await r.json().catch(() => ({ error: "not available" })));
      const { key } = (await r.json()) as { key: string };
      return json(200, { url: await presign(env, "GET", key, 300), expires_in: 300 });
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
