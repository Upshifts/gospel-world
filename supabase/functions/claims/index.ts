// BARAK · Claims: copyright complaints from anyone, without an account.
// POST { action, ... }: file, case, say. The private link is the only key to a case; only its hash is kept.
import { createClient } from "jsr:@supabase/supabase-js@2";

const SERVICE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const db = createClient(Deno.env.get("SUPABASE_URL")!, SERVICE, { auth: { persistSession: false, autoRefreshToken: false } });
const GATEWAY = "https://gospel-world-playback.nnorest08.workers.dev";
const cors = { "Access-Control-Allow-Origin": GATEWAY, "Access-Control-Allow-Methods": "POST, OPTIONS", "Access-Control-Allow-Headers": "authorization, apikey, content-type", Vary: "Origin" };
const json = (status: number, body: unknown) => new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json", "Cache-Control": "no-store" } });
const sha = async (s: string) => [...new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s)))].map((x) => x.toString(16).padStart(2, "0")).join("");
const KNOWN = ["busy", "song", "honest", "text", "email", "link", "closed"];

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors });
  const b = req.method === "POST" ? await req.json().catch(() => null) as Record<string, unknown> | null : null;
  if (!b) return json(400, { error: "form" });
  const answer = async (name: string, args: Record<string, unknown>, ok: (d: unknown) => Response) => {
    const { data, error } = await db.rpc(name, args);
    if (!error) return ok(data);
    if (KNOWN.includes(error.message)) return json(error.message === "busy" ? 429 : 400, { error: error.message });
    if (/violates|null value|invalid input/.test(error.message)) return json(400, { error: "form" });
    console.error("claims", error.message);
    return json(500, { error: "server" });
  };
  if (b.action === "file") {
    if (b.website2) return json(200, { number: 0, code: "" }); // a hidden box only robots fill in
    const code = btoa(String.fromCharCode(...crypto.getRandomValues(new Uint8Array(32)))).replace(/\+/g, "-").replace(/\//g, "_").replace(/=/g, "");
    const sender = await sha(SERVICE.slice(-24) + "|claims|" + (req.headers.get("cf-connecting-ip") ?? "unknown")); // the address itself is never kept
    const p: Record<string, unknown> = { honest: b.honest === true };
    for (const k of ["song", "type", "name", "email", "phone", "role", "text", "link"]) if (typeof b[k] === "string") p[k] = (b[k] as string).slice(0, 5000);
    return answer("claim_file", { p, p_sender: sender, p_code: await sha(code) }, (n) => json(200, { number: n, code }));
  }
  if (typeof b.code !== "string" || !/^[A-Za-z0-9_-]{40,50}$/.test(b.code)) return json(404, { error: "link" });
  const code = await sha(b.code);
  if (b.action === "case") return answer("claim_case", { p_code: code }, (d) => (d ? json(200, d) : json(404, { error: "link" })));
  if (b.action === "say") return answer("claim_say", { p_code: code, p_text: typeof b.text === "string" ? b.text : "", p_withdraw: b.withdraw === true }, () => json(200, { ok: true }));
  return json(400, { error: "form" });
});
