// BARAK · Offline: listener accounts on the phone, and the licences for songs kept there.
// POST { action, ... }. The phone proves itself with "device" and "secret"; only the secret's hash is stored.
//   nobody signed in:  signup, login
//   a phone:           issue, check, phones, remove_phone, signout, delete_account
// Phones reach this through Barak's own server, which signs the country and address it sees. Without that
// signature the country is unknown and no song is given out. Nothing the phone says can change it.
import { createClient } from "jsr:@supabase/supabase-js@2";

const URL_ = Deno.env.get("SUPABASE_URL")!, SERVICE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const PUBLIC = Deno.env.get("SUPABASE_PUBLISHABLE_KEY") ?? Deno.env.get("SUPABASE_ANON_KEY")!;
const GATEWAY = "https://gospel-world-playback.nnorest08.workers.dev";
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const EMAIL = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;
const json = (status: number, body: unknown) => new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json", "Cache-Control": "no-store" } });
class Stop extends Error { constructor(public status: number, message: string) { super(message); } }
const client = (key: string) => createClient(URL_, key, { auth: { persistSession: false, autoRefreshToken: false } });
const sha = async (s: string) => [...new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s)))].map((x) => x.toString(16).padStart(2, "0")).join("");
const text = (v: unknown, max: number) => (typeof v === "string" ? v.trim().slice(0, max) : "");

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return json(405, { error: "method" });
  try {
    const b = await req.json().catch(() => null) as Record<string, unknown> | null;
    if (!b || typeof b.action !== "string") throw new Stop(400, "action");
    return json(200, await run(b.action, b, req));
  } catch (e) {
    if (e instanceof Stop) return json(e.status, { error: e.message });
    console.error("offline", e instanceof Error ? e.message : "unknown");
    return json(500, { error: "server" });
  }
});

async function run(action: string, b: Record<string, unknown>, req: Request): Promise<unknown> {
  const db = client(SERVICE);
  let country: string | null = null, ip = req.headers.get("cf-connecting-ip") ?? "unknown";
  const said = req.headers.get("x-barak-from") ?? "";
  if (/^[A-Z]{0,2}\|[^|]{3,60}\|\d{13}\|[0-9a-f]{64}$/.test(said)) {
    const r = await fetch(GATEWAY + "/offline/from", { method: "POST", body: said }).then((x) => x.json()).catch(() => null);
    if (r?.ok === true) { country = said.split("|")[0] || null; ip = said.split("|")[1]!; }
  }
  const call = async (name: string, args: Record<string, unknown>) => { const { data, error } = await db.rpc(name, args); if (error) throw new Error(name + ": " + error.message); return data; };

  if (action === "signup" || action === "login") {
    const email = text(b.email, 254).toLowerCase(), password = typeof b.password === "string" ? b.password : "";
    if (!EMAIL.test(email)) throw new Stop(400, "email");
    let user: string;
    if (action === "signup") {
      const name = text(b.name, 80);
      if (!name) throw new Stop(400, "name");
      if (password.length < 10 || password.length > 72) throw new Stop(400, "password");
      // Whole neighbourhoods can share one address on mobile networks, so the limit per address is generous.
      if (!await call("offline_attempt", { p_key: await sha(SERVICE.slice(-24) + "|ip|" + ip), p_kind: "signup", p_max: 40 })) throw new Stop(429, "busy");
      // Marked as usable without a letter to the address. It gives access to nothing but this listener's own songs.
      const { data, error } = await db.auth.admin.createUser({ email, password, email_confirm: true, user_metadata: { display_name: name, email_checked: false } });
      if (error || !data.user) throw new Stop(400, /already|exists/i.test(error?.message ?? "") ? "exists" : "password");
      user = data.user.id;
    } else {
      if (!await call("offline_attempt", { p_key: await sha(SERVICE.slice(-24) + "|ip|" + ip), p_kind: "login", p_max: 60 }) ||
          !await call("offline_attempt", { p_key: await sha(SERVICE.slice(-24) + "|mail|" + email), p_kind: "login", p_max: 8 })) throw new Stop(429, "busy");
      const asker = client(PUBLIC), { data, error } = await asker.auth.signInWithPassword({ email, password });
      if (error || !data.user) throw new Stop(400, "creds");
      user = data.user.id;
      await asker.auth.signOut({ scope: "local" });
    }
    const secret = btoa(String.fromCharCode(...crypto.getRandomValues(new Uint8Array(32)))).replace(/\+/g, "-").replace(/\//g, "_").replace(/=/g, "");
    const device = await call("offline_add_phone", { p_user: user, p_name: text(b.phone, 80), p_hash: await sha(secret) });
    const { data: p } = await db.from("profiles").select("display_name").eq("id", user).maybeSingle();
    return { device, secret, email, name: p?.display_name ?? "" };
  }

  if (!UUID.test(String(b.device ?? "")) || typeof b.secret !== "string") throw new Stop(401, "signin");
  const { data: phone } = await db.from("listener_devices").select("id,user_id,revoked_at").eq("id", b.device).eq("secret_hash", await sha(b.secret)).maybeSingle();
  if (!phone) throw new Stop(401, "signin");
  // Plays made while the licence was good still arrive after a phone is signed out elsewhere.
  if (action === "check" && Array.isArray(b.plays) && b.plays.length) await call("offline_record", { p_device: phone.id, p_events: b.plays.slice(0, 500) });
  if (phone.revoked_at) throw new Stop(401, "signin");

  if (action === "issue") {
    if (!UUID.test(String(b.song ?? ""))) throw new Stop(400, "song");
    const r = await call("offline_issue", { p_device: phone.id, p_song: b.song, p_country: country }) as { error?: string };
    if (r.error) throw new Stop(409, r.error);
    return r;
  }
  if (action === "check") {
    const songs = (Array.isArray(b.songs) ? b.songs : []).filter((x) => UUID.test(String(x))).slice(0, 5000);
    const r = await call("offline_check", { p_device: phone.id, p_country: country, p_songs: songs }) as { error?: string };
    if (r.error) throw new Stop(401, r.error);
    return r;
  }
  if (action === "phones") {
    const { data } = await db.from("listener_devices").select("id,name,last_seen_at").eq("user_id", phone.user_id).is("revoked_at", null).order("last_seen_at", { ascending: false });
    return { phones: (data ?? []).map((x) => ({ id: x.id, name: x.name, seen: x.last_seen_at, here: x.id === phone.id })) };
  }
  if (action === "remove_phone" || action === "signout") {
    const id = action === "signout" ? phone.id : String(b.phone ?? "");
    if (!UUID.test(id)) throw new Stop(400, "phone");
    await call("offline_drop_phone", { p_user: phone.user_id, p_device: id });
    return { ok: true };
  }
  if (action === "delete_account") {
    const { data: u } = await db.auth.admin.getUserById(phone.user_id), email = u.user?.email ?? "";
    if (!await call("offline_attempt", { p_key: await sha(SERVICE.slice(-24) + "|mail|" + email), p_kind: "login", p_max: 8 })) throw new Stop(429, "busy");
    const { error } = await client(PUBLIC).auth.signInWithPassword({ email, password: typeof b.password === "string" ? b.password : "" });
    if (error) throw new Stop(400, "creds");
    const { data: roles } = await db.from("user_roles").select("role").eq("user_id", phone.user_id).neq("role", "listener");
    if (roles?.length) throw new Stop(409, "artist"); // artists and staff have songs and records to settle first
    await call("admin_prepare_account_deletion", { p_user: phone.user_id });
    const { error: gone } = await db.auth.admin.deleteUser(phone.user_id);
    if (gone) throw new Stop(500, "server");
    return { ok: true };
  }
  throw new Stop(400, "action");
}
