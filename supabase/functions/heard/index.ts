// BARAK · Heard: writes down online plays. Accepts only notes signed by Barak's own server, which has
// already checked the play's ticket. It returns nothing about whether the play counted.
import { createClient } from "jsr:@supabase/supabase-js@2";

const GATEWAY = "https://gospel-world-playback.nnorest08.workers.dev";
const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false, autoRefreshToken: false } });
const reply = (status: number, body: unknown) => new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json", "Cache-Control": "no-store" } });

Deno.serve(async (req: Request) => {
  const note = req.headers.get("x-barak-from") ?? "";
  const m = /^([A-Z]{0,2})\|-\|\d{13}\|([0-9a-f-]{36})\|([0-9a-f-]{36})\|(\d{13})\|(\d{1,8})\|([0-9a-f]{64})\|[0-9a-f]{64}$/.exec(note);
  if (req.method !== "POST" || !m) return reply(400, { error: "note" });
  const r = await fetch(GATEWAY + "/offline/from", { method: "POST", body: note }).then((x) => x.json()).catch(() => null);
  if (!r) return reply(503, { error: "later" });
  if (r.ok !== true) return reply(403, { error: "note" });
  const { error } = await db.rpc("record_stream", { p_ticket: m[3], p_song: m[2], p_country: m[1], p_issued: new Date(Number(m[4])).toISOString(), p_ms: Number(m[5]), p_session: m[6] });
  if (error) { console.error("heard", error.message); return reply(500, { error: "server" }); }
  return reply(200, { ok: true });
});
