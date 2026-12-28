// GOSPEL WORLD · M3 · Audio upload URL
// POST { song_id } with the artist's JWT.
// Checks that the caller owns the song's artist and that the song can still
// take new audio (draft or changes requested). Records the quarantine location
// on the song and returns a one-time upload link into the private quarantine bucket.
// Nothing here is published; the transcoder decides what happens next.

import { createClient } from "jsr:@supabase/supabase-js@2";

const QUARANTINE = "quarantine";
const UPLOADABLE_STATUSES = ["draft", "changes_requested"];
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return json({ error: "method not allowed" }, 405);

  const token = req.headers.get("Authorization")?.replace(/^Bearer /, "");
  if (!token) return json({ error: "unauthorised" }, 401);

  const url = Deno.env.get("SUPABASE_URL")!;
  const publishableKey = Deno.env.get("SUPABASE_PUBLISHABLE_KEY") ?? Deno.env.get("SUPABASE_ANON_KEY")!;
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

  const userClient = createClient(url, publishableKey, { auth: { persistSession: false } });
  const { data: userData, error: userError } = await userClient.auth.getUser(token);
  if (userError || !userData.user) return json({ error: "unauthorised" }, 401);
  const uid = userData.user.id;

  let body: { song_id?: unknown };
  try {
    body = await req.json();
  } catch {
    return json({ error: "invalid JSON" }, 400);
  }
  if (typeof body.song_id !== "string" || !UUID.test(body.song_id)) {
    return json({ error: "song_id must be a UUID" }, 400);
  }
  const songId = body.song_id;

  const admin = createClient(url, serviceKey, { auth: { persistSession: false } });

  const { data: song, error: songError } = await admin
    .from("songs")
    .select("id, status, primary_artist_id")
    .eq("id", songId)
    .maybeSingle();
  if (songError) return json({ error: "could not read the song" }, 500);
  if (!song) return json({ error: "song not found" }, 404);

  const { data: owned, error: ownError } = await admin
    .from("artists")
    .select("id")
    .eq("id", song.primary_artist_id)
    .eq("owner_profile_id", uid)
    .maybeSingle();
  if (ownError) return json({ error: "could not check ownership" }, 500);
  if (!owned) return json({ error: "you do not own this song" }, 403);

  if (!UPLOADABLE_STATUSES.includes(song.status)) {
    return json({ error: `audio cannot be replaced while the song is ${song.status}` }, 409);
  }

  const key = `songs/${songId}/${crypto.randomUUID()}.bin`;

  const { error: recordError } = await admin
    .from("song_media")
    .upsert({ song_id: songId, audio_quarantine_key: key }, { onConflict: "song_id" });
  if (recordError) return json({ error: "could not record the upload" }, 500);

  const { data: signed, error: signError } = await admin.storage
    .from(QUARANTINE)
    .createSignedUploadUrl(key);
  if (signError || !signed) return json({ error: "could not create the upload link" }, 500);

  return json({ path: signed.path, token: signed.token, upload_url: signed.signedUrl });
});
