import { createClient } from "npm:@supabase/supabase-js@2";
import { corsHeaders, jsonResponse } from "../_shared/cors.ts";
import { createServiceClient } from "../_shared/deviceAuth.ts";

interface SendCommandBody {
  command_type?: string;
  locker_id?: number | null;
  device_id?: string;
  payload?: {
    pulse_us?: number;
    duration_ms?: number;
  };
}

const ADMIN_COMMANDS = new Set([
  "UNLOCK",
  "UNLOCK_ALL",
  "CLEAR_LOCKOUT",
  "SERVO_TEST",
  "SERVO_STOP",
  "SET_OTP",
]);

function generateFourDigitPin(avoidOtp?: string | null): string {
  for (let i = 0; i < 64; i++) {
    const arr = new Uint32Array(1);
    crypto.getRandomValues(arr);
    const pin = String(arr[0] % 10000).padStart(4, "0");
    if (!avoidOtp || pin !== avoidOtp) {
      return pin;
    }
  }
  const fallback = new Uint32Array(1);
  crypto.getRandomValues(fallback);
  return String(fallback[0] % 10000).padStart(4, "0");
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
  const { data: profile, error: profErr } = await service
    .from("profiles")
    .select("id, role, assigned_locker_id, is_active")
    .eq("id", userData.user.id)
    .maybeSingle();

  if (profErr || !profile || profile.is_active !== true) {
    return jsonResponse({ error: "Account disabled or missing" }, 403);
  }

  let body: SendCommandBody;
  try {
    body = await req.json();
  } catch {
    return jsonResponse({ error: "Invalid JSON body" }, 400);
  }

  const commandType = String(body.command_type ?? "").trim();
  const lockerId =
    body.locker_id === 1 || body.locker_id === 2 ? body.locker_id : null;
  const isAdmin =
    userData.user.app_metadata?.role === "admin" && profile.role === "admin";

  if (!ADMIN_COMMANDS.has(commandType)) {
    return jsonResponse({ error: "Invalid command_type" }, 422);
  }

  if (!isAdmin) {
    // Plan B: Owners use on-demand single-use PINs (Cardless ATM UX) only;
    // direct remote unlock remains Admin-only.
    if (
      profile.role !== "owner" ||
      commandType !== "SET_OTP" ||
      lockerId === null ||
      lockerId !== profile.assigned_locker_id
    ) {
      return jsonResponse({ error: "Forbidden for this account" }, 403);
    }
  }

  const cleanPayload: Record<string, unknown> = {};
  if ((commandType === "UNLOCK" || commandType === "SET_OTP") && lockerId === null) {
    return jsonResponse({ error: `${commandType} requires locker_id 1 or 2` }, 422);
  }

  if (commandType === "SET_OTP") {
    const { data: lockerRow } = await service
      .from("lockers")
      .select("status")
      .eq("id", lockerId)
      .maybeSingle();

    if (!lockerRow || lockerRow.status !== "locked") {
      return jsonResponse({ error: "Locker is not locked" }, 422);
    }

    const otherLockerId = lockerId === 1 ? 2 : 1;
    const { data: otherOtp } = await service
      .from("locker_otps")
      .select("otp_code, expires_at")
      .eq("locker_id", otherLockerId)
      .maybeSingle();

    const otherValid =
      otherOtp?.otp_code &&
      (!otherOtp.expires_at || new Date(otherOtp.expires_at).getTime() > Date.now());

    cleanPayload.otp = generateFourDigitPin(otherValid ? otherOtp.otp_code : null);
    cleanPayload.ttl_sec = 60;
  }

  if (commandType === "SERVO_TEST") {
    const pulseUs = Number(body.payload?.pulse_us);
    const durationMs = Number(body.payload?.duration_ms);
    if (
      lockerId === null ||
      !Number.isInteger(pulseUs) ||
      pulseUs < 500 ||
      pulseUs > 2500 ||
      !Number.isInteger(durationMs) ||
      durationMs < 1 ||
      durationMs > 3000
    ) {
      return jsonResponse(
        {
          error:
            "SERVO_TEST requires locker_id 1|2, pulse_us 500..2500, duration_ms 1..3000",
        },
        422,
      );
    }
    cleanPayload.pulse_us = pulseUs;
    cleanPayload.duration_ms = durationMs;
  }

  let deviceId = String(body.device_id ?? "").trim();
  if (!deviceId) {
    const targetLocker = lockerId ?? 1;
    const { data: lockerRow } = await service
      .from("lockers")
      .select("device_id")
      .eq("id", targetLocker)
      .maybeSingle();
    deviceId = lockerRow?.device_id ?? "locker-unit-01";
  }

  const { data: inserted, error: insErr } = await service
    .from("locker_commands")
    .insert({
      device_id: deviceId,
      locker_id: lockerId,
      command_type: commandType,
      payload: cleanPayload,
      status: "pending",
      requested_by: profile.id,
    })
    .select("id, device_id, locker_id, command_type, status, created_at, expires_at")
    .single();

  if (insErr) {
    return jsonResponse({ error: "Failed to enqueue command" }, 500);
  }

  return jsonResponse({ ok: true, command: inserted }, 201);
});
