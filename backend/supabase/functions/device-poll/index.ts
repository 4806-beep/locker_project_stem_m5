import { corsHeaders, jsonResponse } from "../_shared/cors.ts";
import { createServiceClient, verifyDeviceRequest } from "../_shared/deviceAuth.ts";

interface PollBody {
  device_id?: string;
  fw_version?: string;
  rssi?: number;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  let body: PollBody = {};
  try {
    body = await req.json();
  } catch {
    return jsonResponse({ error: "Invalid JSON body" }, 400);
  }

  const deviceId = String(body.device_id ?? "").trim();
  if (!deviceId) {
    return jsonResponse({ error: "Missing device_id" }, 422);
  }

  const supabase = createServiceClient();
  const verified = await verifyDeviceRequest(supabase, req, deviceId);
  if (!verified) {
    return jsonResponse({ error: "Unauthorized device" }, 401);
  }

  const patch: Record<string, unknown> = {
    last_seen_at: new Date().toISOString(),
  };
  if (typeof body.rssi === "number" && Number.isFinite(body.rssi)) {
    patch.rssi = Math.round(body.rssi);
  }
  if (typeof body.fw_version === "string" && body.fw_version.length > 0) {
    patch.fw_version = body.fw_version.slice(0, 32);
  }
  await supabase.from("devices").update(patch).eq("device_id", deviceId);

  const { data: rows, error } = await supabase.rpc("claim_next_device_command", {
    p_device_id: deviceId,
  });

  if (error) {
    return jsonResponse({ error: "Failed to poll commands" }, 500);
  }

  const cmd = Array.isArray(rows) && rows.length > 0 ? rows[0] : null;
  return jsonResponse({
    ok: true,
    command: cmd,
  });
});
