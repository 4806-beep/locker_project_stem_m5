import { createClient, type SupabaseClient } from "npm:@supabase/supabase-js@2";
import { timingSafeEqual } from "jsr:@std/crypto/timing-safe-equal";

const encoder = new TextEncoder();

export function createServiceClient(): SupabaseClient {
  const url = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !serviceKey) {
    throw new Error("Missing SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY");
  }
  return createClient(url, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
}

async function sha256Hex(value: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", encoder.encode(value));
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

function constantTimeHexEqual(a: string, b: string): boolean {
  const normA = a.trim().toLowerCase();
  const normB = b.trim().toLowerCase();
  if (normA.length === 0 || normA.length !== normB.length) {
    return false;
  }
  return timingSafeEqual(encoder.encode(normA), encoder.encode(normB));
}

export interface VerifiedDevice {
  deviceId: string;
}

/**
 * Verifies x-device-secret against public.devices.secret_hash using constant-time
 * comparison and strictly enforces devices.is_active === true (no global bypass).
 */
export async function verifyDeviceRequest(
  supabase: SupabaseClient,
  req: Request,
  deviceId: string,
): Promise<VerifiedDevice | null> {
  const secret = req.headers.get("x-device-secret") ?? "";
  if (!deviceId || secret.length < 8) {
    return null;
  }

  const { data: device, error } = await supabase
    .from("devices")
    .select("device_id, secret_hash, is_active")
    .eq("device_id", deviceId)
    .maybeSingle();

  if (error || !device || device.is_active !== true) {
    return null;
  }

  const storedHash = String(device.secret_hash ?? "");
  if (!/^[a-f0-9]{64}$/i.test(storedHash)) {
    return null;
  }

  const incomingHash = await sha256Hex(secret);
  if (!constantTimeHexEqual(incomingHash, storedHash)) {
    return null;
  }

  return { deviceId: device.device_id };
}
