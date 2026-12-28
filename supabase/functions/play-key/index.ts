import { createClient } from "jsr:@supabase/supabase-js@2";

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json", "Cache-Control": "no-store" } });

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const COUNTRY = /^[A-Z]{2}$/;

// Called only by the playback Worker. Returns the storage path of a song's
// published audio when the licence allows streaming; it never returns a link.
Deno.serve(async (req: Request) => {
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

  return json(200, { key: media.audio_published_key });
});
