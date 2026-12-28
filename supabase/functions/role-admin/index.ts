// GOSPEL WORLD · M2 · Role administration
// POST { target_user_id, role, grant } with the caller's JWT.
// The caller is identified from the verified token, never from the request body.
// The database function admin_set_role enforces admin-only access, the
// last-admin rule and the audit log.

import { createClient } from "jsr:@supabase/supabase-js@2";

const ROLES = ["listener", "artist", "moderator", "admin"];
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
  const actor = userData.user.id;

  let body: { target_user_id?: unknown; role?: unknown; grant?: unknown };
  try {
    body = await req.json();
  } catch {
    return json({ error: "invalid JSON" }, 400);
  }

  if (typeof body.target_user_id !== "string" || !UUID.test(body.target_user_id)) {
    return json({ error: "target_user_id must be a UUID" }, 400);
  }
  if (typeof body.role !== "string" || !ROLES.includes(body.role)) {
    return json({ error: "unknown role" }, 400);
  }
  if (typeof body.grant !== "boolean") {
    return json({ error: "grant must be true or false" }, 400);
  }

  const admin = createClient(url, serviceKey, { auth: { persistSession: false } });
  const { error } = await admin.rpc("admin_set_role", {
    p_actor: actor,
    p_target: body.target_user_id,
    p_role: body.role,
    p_grant: body.grant,
  });

  if (error) {
    const refused = /only admins|last admin/.test(error.message);
    return json({ error: error.message }, refused ? 403 : 400);
  }
  return json({ ok: true });
});
