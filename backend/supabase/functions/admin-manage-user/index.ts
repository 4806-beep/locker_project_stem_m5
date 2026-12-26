import { createClient } from "npm:@supabase/supabase-js@2";
import { corsHeaders, jsonResponse } from "../_shared/cors.ts";
import { createServiceClient } from "../_shared/deviceAuth.ts";

interface ManageUserBody {
  action?: "list" | "update";
  target_user_id?: string;
  role?: "user" | "owner" | "admin";
  assigned_locker_id?: number | null;
  is_active?: boolean;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  const authHeader = req.headers.get("Authorization") ?? "";
  const url = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  if (!url || !anonKey || !authHeader.startsWith("Bearer ")) {
    return jsonResponse({ error: "Unauthorized" }, 401);
  }

  const userClient = createClient(url, anonKey, {
    global: { headers: { Authorization: authHeader } },
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data: userData, error: userErr } = await userClient.auth.getUser();
  if (userErr || !userData.user) {
    return jsonResponse({ error: "Unauthorized" }, 401);
  }

  const service = createServiceClient();
  const { data: actor } = await service
    .from("profiles")
    .select("id, role, is_active")
    .eq("id", userData.user.id)
    .maybeSingle();

  const isAdmin =
    userData.user.app_metadata?.role === "admin" &&
    actor?.role === "admin" &&
    actor?.is_active === true;

  if (!isAdmin) {
    return jsonResponse({ error: "Admin role required" }, 403);
  }

  let body: ManageUserBody;
  try {
    body = await req.json();
  } catch {
    return jsonResponse({ error: "Invalid JSON body" }, 400);
  }

  const action = body.action ?? "list";

  if (action === "list") {
    const { data: users, error } = await service
      .from("profiles")
      .select("id, email, display_name, role, assigned_locker_id, is_active, created_at")
      .order("created_at", { ascending: false });

    if (error) {
      return jsonResponse({ error: "Failed to load users" }, 500);
    }
    return jsonResponse({ ok: true, users: users ?? [] });
  }

  if (action === "update") {
    const targetId = String(body.target_user_id ?? "").trim();
    const role = body.role;
    const assignedLockerId =
      body.assigned_locker_id === 1 || body.assigned_locker_id === 2
        ? body.assigned_locker_id
        : null;
    const isActive = body.is_active;

    if (
      !targetId ||
      (role !== "user" && role !== "owner" && role !== "admin") ||
      typeof isActive !== "boolean"
    ) {
      return jsonResponse({ error: "Invalid update payload" }, 422);
    }

    // Prevent owner without a locker from staying ambiguous, or admin from self-demoting/disabling
    if (targetId === actor.id && (role !== "admin" || !isActive)) {
      return jsonResponse(
        { error: "Cannot demote or suspend your own active admin account" },
        422,
      );
    }

    const normalizedLockerId = role === "owner" ? assignedLockerId : null;
    if (role === "owner" && normalizedLockerId === null) {
      return jsonResponse(
        { error: "Role 'owner' requires assigned_locker_id 1 or 2" },
        422,
      );
    }

    const { error: authErr } = await service.auth.admin.updateUserById(targetId, {
      app_metadata: {
        role,
        assigned_locker_id: normalizedLockerId,
      },
    });
    if (authErr) {
      return jsonResponse({ error: "Failed to sync auth app_metadata" }, 500);
    }

    const { data: updated, error: profErr } = await service
      .from("profiles")
      .update({
        role,
        assigned_locker_id: normalizedLockerId,
        is_active: isActive,
      })
      .eq("id", targetId)
      .select("id, email, display_name, role, assigned_locker_id, is_active, created_at")
      .single();

    if (profErr) {
      return jsonResponse({ error: "Failed to update profile" }, 500);
    }

    return jsonResponse({ ok: true, user: updated });
  }

  return jsonResponse({ error: "Unsupported action" }, 422);
});
