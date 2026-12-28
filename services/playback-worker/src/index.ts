// Listener playback and transcoding links. Holds the Backblaze B2 key as Cloudflare
// secrets (B2_KEY_ID, B2_APP_KEY). It never stores a key in code.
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

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const url = new URL(request.url);
    if (request.method === "OPTIONS") return new Response(null, { status: 204, headers: cors });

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
