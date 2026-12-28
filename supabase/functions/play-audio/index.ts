import { createClient } from "jsr:@supabase/supabase-js@2";

// Earlier playback endpoint, kept while listener playback moves to the Worker.
// It issues Supabase storage links after the licence check.
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type",
  "Access-Control-Allow-Methods": "GET, OPTIONS",
};

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json", "Cache-Control": "no-store" } });

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const COUNTRY = /^[A-Z]{2}$/;
const LINK_SECONDS = 300;

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors });
  if (req.method !== "GET") return json(405, { error: "method not allowed" });

  const url = new URL(req.url);
  const songId = url.searchParams.get("song_id") ?? "";
  const countryRaw = (url.searchParams.get("country") ?? "").toUpperCase();
  if (!UUID.test(songId)) return json(400, { error: "song_id must be a UUID" });
  if (countryRaw && !COUNTRY.test(countryRaw)) return json(400, { error: "country must be a 2-letter code" });

  const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: allowed, error: rightsErr } = await admin.rpc("can_stream", { p_song_id: songId, p_country: countryRaw || null, p_purpose: "stream" });
  if (rightsErr) return json(500, { error: "rights check failed" });
  if (!allowed) return json(404, { error: "not available to stream" });

  const { data: media, error: mediaErr } = await admin.from("song_media").select("audio_published_key").eq("song_id", songId).maybeSingle();
  if (mediaErr) return json(500, { error: "lookup failed" });
  if (!media?.audio_published_key) return json(404, { error: "audio not processed yet" });

  const { data: signed, error: signErr } = await admin.storage.from("published").createSignedUrl(media.audio_published_key, LINK_SECONDS);
  if (signErr || !signed) return json(500, { error: "could not create link" });
  return json(200, { url: signed.signedUrl, expires_in: LINK_SECONDS });
});
