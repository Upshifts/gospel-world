import { createClient } from "jsr:@supabase/supabase-js@2";

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json", "Cache-Control": "no-store" } });

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

// Used only by the transcoding job. Every action requires a signed-in admin.
// actions: verify | source (signed read link for a quarantined original) | record (store transcode result)
Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return json(405, { error: "method not allowed" });
  const token = (req.headers.get("authorization") ?? "").replace(/^Bearer /, "");
  if (!token) return json(401, { error: "sign in first" });

  const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: userData, error: userErr } = await admin.auth.getUser(token);
  if (userErr || !userData.user) return json(401, { error: "sign in first" });
  const { data: role } = await admin.from("user_roles").select("role").eq("user_id", userData.user.id).eq("role", "admin").maybeSingle();
  if (!role) return json(403, { error: "admins only" });

  const body = await req.json().catch(() => null);
  if (!body || typeof body.action !== "string") return json(400, { error: "action required" });

  if (body.action === "verify") return json(200, { ok: true });

  if (body.action === "source") {
    if (!UUID.test(body.song_id ?? "")) return json(400, { error: "song_id must be a UUID" });
    const { data: media } = await admin.from("song_media").select("audio_quarantine_key").eq("song_id", body.song_id).maybeSingle();
    if (!media?.audio_quarantine_key) return json(404, { error: "no upload for this song" });
    const { data: signed, error: signErr } = await admin.storage.from("quarantine").createSignedUrl(media.audio_quarantine_key, 300);
    if (signErr || !signed) return json(500, { error: "could not create read link" });
    return json(200, { url: signed.signedUrl, key: media.audio_quarantine_key });
  }

  if (body.action === "record") {
    const { error } = await admin.rpc("admin_record_transcode", {
      p_song_id: body.song_id,
      p_quarantine_key: body.quarantine_key,
      p_original_sha256: body.original_sha256,
      p_codec: body.codec,
      p_loudness_lufs: body.loudness_lufs,
      p_variants: body.variants,
    });
    if (error) return json(409, { error: error.message });
    return json(200, { ok: true });
  }

  return json(400, { error: "unknown action" });
});
