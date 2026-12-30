// BARAK · Portal: the steps of the artist, label and review pages that need more than the database.
// POST { action, ... }. Every action checks who is asking. Rights decisions stay in the database.
//   nobody signed in:  join, invite, redeem
//   artists, labels:   audio_link, audio_done, doc_link, doc_done, doc_remove
//   rights admins:     make_invite, listen, open_doc, approve
import { createClient } from "jsr:@supabase/supabase-js@2";

const URL_ = Deno.env.get("SUPABASE_URL")!, SERVICE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const PUBLIC = Deno.env.get("SUPABASE_PUBLISHABLE_KEY") ?? Deno.env.get("SUPABASE_ANON_KEY")!;
const GATEWAY = "https://gospel-world-playback.nnorest08.workers.dev";
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const MB = 1024 * 1024;
const AUDIO_MAX = 40 * MB, DOC_MAX = 10 * MB;
const DOC_KINDS = ["signed_agreement", "master_permission", "composition_permission", "sample_permission", "other"];

const cors = { "Access-Control-Allow-Origin": GATEWAY, "Access-Control-Allow-Methods": "POST, OPTIONS", "Access-Control-Allow-Headers": "authorization, apikey, content-type", Vary: "Origin" };
const json = (status: number, body: unknown) => new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json", "Cache-Control": "no-store" } });
class Stop extends Error { constructor(public status: number, message: string) { super(message); } }
const service = () => createClient(URL_, SERVICE, { auth: { persistSession: false, autoRefreshToken: false } });
const hex = (b: ArrayBuffer) => [...new Uint8Array(b)].map((x) => x.toString(16).padStart(2, "0")).join("");
const sha = async (d: BufferSource | string) => hex(await crypto.subtle.digest("SHA-256", typeof d === "string" ? new TextEncoder().encode(d) : d));
const text = (v: unknown, max: number) => (typeof v === "string" ? v.trim().slice(0, max) : "");
const starts = (b: Uint8Array, at: number, s: string) => [...s].every((c, i) => b[at + i] === c.charCodeAt(0));

// What the bytes really are. The file name and the browser's own claim are ignored.
export function audioType(b: Uint8Array): { codec: string; mime: string } | null {
  if (starts(b, 0, "ID3") || (b[0] === 0xff && (b[1]! & 0xe6) === 0xe2)) return { codec: "mp3", mime: "audio/mpeg" };
  if (starts(b, 4, "ftyp") && ["M4A ", "mp42", "isom", "M4B ", "mp41", "iso2"].some((x) => starts(b, 8, x))) return { codec: "aac", mime: "audio/mp4" };
  return null;
}
export function docType(b: Uint8Array): string | null {
  if (starts(b, 0, "%PDF-")) return "application/pdf";
  if (b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff) return "image/jpeg";
  if (b[0] === 0x89 && starts(b, 1, "PNG")) return "image/png";
  return null;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors });
  if (req.method !== "POST") return json(405, { error: "method" });
  try {
    const b = await req.json().catch(() => null) as Record<string, unknown> | null;
    if (!b || typeof b.action !== "string") throw new Stop(400, "action");
    return json(200, await run(b.action, b, req));
  } catch (e) {
    if (e instanceof Stop) return json(e.status, { error: e.message });
    console.error("portal", e instanceof Error ? e.message : "unknown");
    return json(500, { error: "server" });
  }
});

async function run(action: string, b: Record<string, unknown>, req: Request): Promise<unknown> {
  const db = service();
  if (action === "join") return join(db, b, req);
  if (action === "invite" || action === "redeem") {
    const code = text(b.code, 100);
    if (!/^[A-Za-z0-9_-]{32,64}$/.test(code)) throw new Stop(404, "link");
    const { data: i } = await db.from("portal_invites").select("id,kind,email,name,user_id").eq("code_hash", await sha(code)).is("used_at", null).gt("expires_at", new Date().toISOString()).maybeSingle();
    if (!i) throw new Stop(404, "link");
    if (action === "invite") return { kind: i.kind, email: i.email, name: i.name };
    return redeem(db, i, b);
  }

  const token = (req.headers.get("authorization") ?? "").replace(/^Bearer /, "");
  const { data: who } = token ? await db.auth.getUser(token) : { data: null };
  if (!who?.user) throw new Stop(401, "signin");
  const uid = who.user.id;
  const me = createClient(URL_, PUBLIC, { auth: { persistSession: false, autoRefreshToken: false }, global: { headers: { Authorization: "Bearer " + token } } });
  const { data: roleRows } = await db.from("user_roles").select("role").eq("user_id", uid);
  const roles = (roleRows ?? []).map((r) => r.role as string);

  if (["audio_link", "audio_done", "doc_link", "doc_done", "doc_remove"].includes(action)) {
    if (!roles.includes("artist")) throw new Stop(403, "artist");
    const sub = await mine(db, uid, b.submission);
    if (action === "audio_link") {
      const size = Number(b.size);
      if (!(size > 0 && size <= AUDIO_MAX)) throw new Stop(400, "size");
      const key = `songs/${sub.song_id}/${crypto.randomUUID()}.bin`;
      const { data, error } = await db.storage.from("quarantine").createSignedUploadUrl(key);
      if (error || !data) throw new Stop(500, "server");
      return { url: data.signedUrl, key };
    }
    if (action === "audio_done") {
      const key = text(b.key, 200);
      if (!new RegExp(`^songs/${sub.song_id}/[0-9a-f-]{36}\\.bin$`).test(key)) throw new Stop(400, "file");
      const { data: file } = await db.storage.from("quarantine").download(key);
      if (!file) throw new Stop(400, "file");
      const bytes = new Uint8Array(await file.arrayBuffer()), type = audioType(bytes);
      if (!type || bytes.length > AUDIO_MAX || bytes.length < 50_000) { await db.storage.from("quarantine").remove([key]); throw new Stop(400, "audio"); }
      const { data: old } = await db.from("song_media").select("audio_quarantine_key").eq("song_id", sub.song_id).maybeSingle();
      const { error } = await db.from("song_media").upsert({ song_id: sub.song_id, audio_quarantine_key: key, sha256: await sha(bytes), codec: type.codec, audio_published_key: null, variants: [] }, { onConflict: "song_id" });
      if (error) throw new Stop(500, "server");
      if (old?.audio_quarantine_key && old.audio_quarantine_key !== key) await db.storage.from("quarantine").remove([old.audio_quarantine_key]);
      return { ok: true };
    }
    if (action === "doc_link") {
      const size = Number(b.size), kind = text(b.kind, 40);
      if (!DOC_KINDS.includes(kind)) throw new Stop(400, "kind");
      if (!(size > 0 && size <= DOC_MAX)) throw new Stop(400, "size");
      const { count } = await db.from("submission_documents").select("id", { count: "exact", head: true }).eq("submission_id", sub.id);
      if ((count ?? 0) >= 15) throw new Stop(400, "many");
      const key = `${sub.id}/${crypto.randomUUID()}`;
      const { data, error } = await db.storage.from("rights-documents").createSignedUploadUrl(key);
      if (error || !data) throw new Stop(500, "server");
      return { url: data.signedUrl, key };
    }
    if (action === "doc_done") {
      const key = text(b.key, 200), kind = text(b.kind, 40);
      if (!new RegExp(`^${sub.id}/[0-9a-f-]{36}$`).test(key) || !DOC_KINDS.includes(kind)) throw new Stop(400, "file");
      const { data: file } = await db.storage.from("rights-documents").download(key);
      if (!file) throw new Stop(400, "file");
      const bytes = new Uint8Array(await file.arrayBuffer()), mime = docType(bytes);
      if (!mime || bytes.length > DOC_MAX) { await db.storage.from("rights-documents").remove([key]); throw new Stop(400, "document"); }
      const { error } = await db.from("submission_documents").insert({ submission_id: sub.id, kind, file_name: text(b.name, 200) || "document", storage_key: key, mime, size_bytes: bytes.length, sha256: await sha(bytes), uploaded_by: uid });
      if (error) throw new Stop(400, "file");
      return { ok: true };
    }
    const id = String(b.document ?? "");
    if (!UUID.test(id)) throw new Stop(400, "file");
    const { data: gone } = await db.from("submission_documents").delete().eq("id", id).eq("submission_id", sub.id).select("storage_key").maybeSingle();
    if (gone) await db.storage.from("rights-documents").remove([gone.storage_key]);
    return { ok: true };
  }

  if (!roles.includes("admin")) throw new Stop(403, "admin");
  if (action === "make_invite") {
    const raw = crypto.getRandomValues(new Uint8Array(24)), code = btoa(String.fromCharCode(...raw)).replace(/\+/g, "-").replace(/\//g, "_");
    const { error } = await me.rpc("admin_create_invite", { p_hash: await sha(code), p_kind: text(b.kind, 20), p_email: text(b.email, 254), p_name: text(b.name, 120), p_country: text(b.country, 2), p_request: b.request ?? null, p_user: b.user ?? null });
    if (error) throw new Stop(400, error.message);
    return { link: GATEWAY + "/studio#/invite/" + code };
  }
  if (action === "open_doc") {
    if (!UUID.test(String(b.document ?? ""))) throw new Stop(400, "file");
    const { data: d } = await db.from("submission_documents").select("storage_key").eq("id", b.document).maybeSingle();
    const { data } = d ? await db.storage.from("rights-documents").createSignedUrl(d.storage_key, 300) : { data: null };
    if (!data) throw new Stop(404, "file");
    return { url: data.signedUrl };
  }
  if (!UUID.test(String(b.submission ?? ""))) throw new Stop(400, "submission");
  const { data: sub } = await db.from("submissions").select("id,song_id,status").eq("id", b.submission).maybeSingle();
  if (!sub?.song_id || !["submitted", "in_review"].includes(sub.status)) throw new Stop(409, "not waiting for review");
  const { data: media } = await db.from("song_media").select("audio_quarantine_key,sha256,codec").eq("song_id", sub.song_id).maybeSingle();
  if (!media?.audio_quarantine_key) throw new Stop(409, "audio");
  if (action === "listen") {
    const { data } = await db.storage.from("quarantine").createSignedUrl(media.audio_quarantine_key, 600);
    if (!data) throw new Stop(404, "file");
    return { url: data.signedUrl };
  }
  if (action === "approve") {
    // The file is copied to the player's storage only now, and only if it is still the one that was checked.
    const { data: file } = await db.storage.from("quarantine").download(media.audio_quarantine_key);
    if (!file) throw new Stop(409, "audio");
    const bytes = new Uint8Array(await file.arrayBuffer()), type = audioType(bytes);
    if (!type || await sha(bytes) !== media.sha256) throw new Stop(409, "audio changed");
    const l = await fetch(GATEWAY + "/job/links", { method: "POST", headers: { Authorization: "Bearer " + token, "Content-Type": "application/json" }, body: JSON.stringify({ song_id: sub.song_id, variants: ["original"] }) });
    if (!l.ok) throw new Stop(502, "storage");
    const link = (await l.json()).links.original as { key: string; upload_url: string };
    let put: Response | null = null;
    for (let n = 0; n < 3 && !put?.ok; n++) { put = await fetch(link.upload_url, { method: "PUT", headers: { "Content-Type": type.mime }, body: bytes }); if (!put.ok) await put.body?.cancel(); }
    if (!put?.ok) throw new Stop(502, "storage");
    const { data: song } = await db.from("songs").select("duration_ms").eq("id", sub.song_id).single();
    const kbps = song?.duration_ms ? Math.max(1, Math.min(2000, Math.round(bytes.length * 8 / song.duration_ms))) : 128;
    const { error: recErr } = await db.rpc("admin_record_transcode", { p_song_id: sub.song_id, p_quarantine_key: media.audio_quarantine_key, p_original_sha256: media.sha256, p_codec: type.codec, p_loudness_lufs: null, p_variants: [{ name: "original", key: link.key, codec: type.codec, bitrate_kbps: kbps, size_bytes: bytes.length, sha256: media.sha256 }] });
    if (recErr) throw new Stop(409, recErr.message);
    // Runs as the admin who is signed in, so the records carry their name.
    const { data, error } = await me.rpc("admin_approve_song", { p_submission: sub.id, p_checks: b.checks ?? {}, p_terms: b.terms ?? {} });
    if (error) throw new Stop(409, error.message);
    return data;
  }
  throw new Stop(400, "action");
}

type Db = ReturnType<typeof service>;

async function mine(db: Db, uid: string, id: unknown) {
  if (!UUID.test(String(id ?? ""))) throw new Stop(400, "submission");
  const { data: s } = await db.from("submissions").select("id,song_id,status,artists!inner(owner_profile_id,manager_profile_id)").eq("id", id).maybeSingle();
  const a = s?.artists as unknown as { owner_profile_id: string | null; manager_profile_id: string | null } | undefined;
  if (!s || !a || (a.owner_profile_id !== uid && a.manager_profile_id !== uid)) throw new Stop(404, "not your song");
  if (!["draft", "changes_requested"].includes(s.status)) throw new Stop(409, "already sent");
  return s as { id: string; song_id: string };
}

async function join(db: Db, b: Record<string, unknown>, req: Request) {
  if (text(b.website2, 10)) return { ok: true }; // a hidden box only robots fill in
  const ip = (req.headers.get("x-forwarded-for") ?? "").split(",")[0]!.trim() || "unknown";
  const sender = await sha(SERVICE.slice(-24) + "|" + ip), day = new Date(Date.now() - 864e5).toISOString(); // the address itself is never kept
  const [one, all] = await Promise.all([
    db.from("join_requests").select("id", { count: "exact", head: true }).eq("sender_hash", sender).gt("created_at", day),
    db.from("join_requests").select("id", { count: "exact", head: true }).gt("created_at", day),
  ]);
  if ((one.count ?? 9) >= 3 || (all.count ?? 999) >= 200) throw new Stop(429, "busy");
  const link = text(b.link, 300);
  const { error } = await db.from("join_requests").insert({
    kind: text(b.kind, 20), name: text(b.name, 120), contact_name: text(b.contact, 120), email: text(b.email, 254).toLowerCase(), phone: text(b.phone, 24) || null,
    country_code: text(b.country, 2) || null, link: link ? (/^https?:\/\//.test(link) ? link : "https://" + link) : null, message: text(b.message, 2000) || null, sender_hash: sender,
  });
  if (error) throw new Stop(400, "form");
  return { ok: true };
}

async function redeem(db: Db, i: { id: string; kind: string; email: string; name: string | null; user_id: string | null }, b: Record<string, unknown>) {
  const password = typeof b.password === "string" ? b.password : "";
  if (password.length < 10 || password.length > 72) throw new Stop(400, "password");
  // Claimed first, so one link can never be used twice at the same moment.
  const { data: got } = await db.from("portal_invites").update({ used_at: new Date().toISOString() }).eq("id", i.id).is("used_at", null).select("id").maybeSingle();
  if (!got) throw new Stop(404, "link");
  const release = () => db.from("portal_invites").update({ used_at: null }).eq("id", i.id);
  if (i.kind === "password") {
    const { error } = await db.auth.admin.updateUserById(i.user_id!, { password, email_confirm: true });
    if (error) { await release(); throw new Stop(400, "password"); }
    return { ok: true, email: i.email };
  }
  const { data: made, error } = await db.auth.admin.createUser({ email: i.email, password, email_confirm: true, user_metadata: { display_name: i.name } });
  if (error || !made.user) { await release(); throw new Stop(400, /already|exists/i.test(error?.message ?? "") ? "exists" : "password"); }
  const { error: joinErr } = await db.rpc("portal_finish_invite", { p_invite: i.id, p_user: made.user.id });
  if (joinErr) { await db.auth.admin.deleteUser(made.user.id); await release(); throw new Stop(500, "server"); }
  return { ok: true, email: i.email };
}
