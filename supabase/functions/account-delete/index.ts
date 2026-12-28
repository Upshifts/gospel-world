// GOSPEL WORLD · M2 · Account deletion
// POST { confirm: "DELETE" } with the caller's JWT. Deletes the caller's own account.
// Step 1: the database pre-check refuses accounts that own an artist profile
//         and writes an audit entry.
// Step 2: the auth user is deleted. Owned content cascades; audit and
//         attribution records keep the user id as plain data.

import { createClient } from "jsr:@supabase/supabase-js@2";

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

  let body: { confirm?: unknown };
  try {
    body = await req.json();
  } catch {
    return json({ error: "invalid JSON" }, 400);
  }
  if (body.confirm !== "DELETE") {
    return json({ error: 'send {"confirm":"DELETE"} to confirm account deletion' }, 400);
  }

  const admin = createClient(url, serviceKey, { auth: { persistSession: false } });

  const { error: precheckError } = await admin.rpc("admin_prepare_account_deletion", { p_user: uid });
  if (precheckError) {
    return json({ error: precheckError.message }, 409);
  }

  const { error: deleteError } = await admin.auth.admin.deleteUser(uid);
  if (deleteError) {
    return json({ error: "deletion failed; please try again" }, 500);
  }
  return json({ ok: true });
});
