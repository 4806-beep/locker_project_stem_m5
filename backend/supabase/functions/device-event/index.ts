import { corsHeaders, jsonResponse } from "../_shared/cors.ts";
import { createServiceClient, verifyDeviceRequest } from "../_shared/deviceAuth.ts";

interface DeviceEventBody {
  device_id?: string;
  event_id?: string;
  event_type?: string;
  locker_id?: number;
  locker_state?: string;
  otp?: string;
  on_boot?: boolean;
  attempts?: number;
  lockout_sec?: number;
  command_id?: string;
  ack_status?: string;
  error_code?: string;
  rssi?: number;
  fw_version?: string;
  lockers?: Array<{ id?: number; state?: string; otp?: string }>;
}

const VALID_STATES = new Set(["locked", "open", "unlocked_wait_open", "tamper"]);

function isValidOtp(val: unknown): val is string {
  return typeof val === "string" && /^[0-9]{4}$/.test(val);
}

async function clearLockerOtp(
  supabase: ReturnType<typeof createServiceClient>,
  lockerId: number,
) {
  await supabase.from("locker_otps").delete().eq("locker_id", lockerId);
}

async function upsertLockerOtp(
  supabase: ReturnType<typeof createServiceClient>,
  lockerId: number,
  otp: string,
  expiresAtIso?: string | null,
) {
  await supabase.from("locker_otps").upsert(
    {
      locker_id: lockerId,
      otp_code: otp,
      expires_at: expiresAtIso ?? null,
      updated_at: new Date().toISOString(),
    },
    { onConflict: "locker_id" },
  );
}

async function insertIdempotentEvent(
  supabase: ReturnType<typeof createServiceClient>,
  row: {
    device_id: string;
    client_event_id: string | null;
    locker_id: number | null;
    event_type: string;
    severity: "info" | "warning" | "critical";
    title_th: string;
    description_th: string;
    next_step_th: string | null;
    metadata: Record<string, unknown>;
  },
): Promise<{ inserted: boolean; error?: string }> {
  if (row.client_event_id) {
    const { data: existing } = await supabase
      .from("locker_events")
      .select("id")
      .eq("device_id", row.device_id)
      .eq("client_event_id", row.client_event_id)
      .maybeSingle();

    if (existing) {
      return { inserted: false };
    }
  }

  const { error } = await supabase.from("locker_events").insert(row);
  if (error) {
    // 23505 unique_violation on concurrent retry of same client_event_id
    if (error.code === "23505") {
      return { inserted: false };
    }
    return { inserted: false, error: error.message };
  }
  return { inserted: true };
}

/**
 * Optional push dispatch stub honoring notification_preferences.show_otp_on_lock_screen = false.
 * FCM HTTP v1 / APNs background dispatch will be wired when FCM/APNs credentials are configured.
 */
async function maybeDispatchPushPreview(
  supabase: ReturnType<typeof createServiceClient>,
  lockerId: number | null,
  eventType: string,
  otp?: string,
) {
  if (!lockerId || eventType !== "OTP_CREATED" || !isValidOtp(otp)) {
    return;
  }
  const { data: owners } = await supabase
    .from("profiles")
    .select("id, notification_preferences(show_otp_on_lock_screen, push_enabled)")
    .eq("is_active", true)
    .or(`role.eq.admin,and(role.eq.owner,assigned_locker_id.eq.${lockerId})`);

  // Notification payloads are prepared without leaking OTP unless user explicitly opted in.
  void owners;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  let body: DeviceEventBody;
  try {
    body = await req.json();
  } catch {
    return jsonResponse({ error: "Invalid JSON body" }, 400);
  }

  const deviceId = String(body.device_id ?? "").trim();
  const eventType = String(body.event_type ?? "").trim();
  const clientEventId = body.event_id ? String(body.event_id).trim() : null;

  if (!deviceId || !eventType) {
    return jsonResponse({ error: "Missing device_id or event_type" }, 422);
  }

  const supabase = createServiceClient();
  const verified = await verifyDeviceRequest(supabase, req, deviceId);
  if (!verified) {
    return jsonResponse({ error: "Unauthorized device" }, 401);
  }

  const nowIso = new Date().toISOString();
  const devicePatch: Record<string, unknown> = { last_seen_at: nowIso };
  if (typeof body.rssi === "number" && Number.isFinite(body.rssi)) {
    devicePatch.rssi = Math.round(body.rssi);
  }
  if (typeof body.fw_version === "string" && body.fw_version.length > 0) {
    devicePatch.fw_version = body.fw_version.slice(0, 32);
  }
  await supabase.from("devices").update(devicePatch).eq("device_id", deviceId);

  const lockerId =
    body.locker_id === 1 || body.locker_id === 2 ? body.locker_id : null;

  switch (eventType) {
    case "OTP_CREATED": {
      if (!lockerId || !isValidOtp(body.otp)) {
        return jsonResponse({ error: "Invalid locker_id or otp" }, 422);
      }

      await supabase
        .from("lockers")
        .update({ status: "locked", updated_at: nowIso })
        .eq("id", lockerId)
        .eq("device_id", deviceId);

      await upsertLockerOtp(supabase, lockerId, body.otp);

      await insertIdempotentEvent(supabase, {
        device_id: deviceId,
        client_event_id: clientEventId,
        locker_id: lockerId,
        event_type: "OTP_CREATED",
        severity: "info",
        title_th: `ตู้ที่ ${lockerId} ล็อคเรียบร้อยแล้ว`,
        description_th: "ปิดประตูสนิทและสร้างรหัสเปิดตู้ชุดใหม่เรียบร้อย",
        next_step_th: null,
        metadata: {},
      });

      await maybeDispatchPushPreview(supabase, lockerId, eventType, body.otp);
      return jsonResponse({ ok: true });
    }

    case "LOCKER_STATE": {
      const st = String(body.locker_state ?? "").trim();
      if (!lockerId || !VALID_STATES.has(st)) {
        return jsonResponse({ error: "Invalid locker_id or locker_state" }, 422);
      }

      await supabase
        .from("lockers")
        .update({ status: st, updated_at: nowIso })
        .eq("id", lockerId)
        .eq("device_id", deviceId);

      if (st === "open" || st === "unlocked_wait_open") {
        await clearLockerOtp(supabase, lockerId);
      } else if (st === "locked") {
        if (isValidOtp(body.otp)) {
          await upsertLockerOtp(supabase, lockerId, body.otp);
        } else {
          await clearLockerOtp(supabase, lockerId);
        }
      }

      const title =
        st === "unlocked_wait_open"
          ? `ตู้ที่ ${lockerId} ปลดล็อคแล้ว`
          : st === "open"
          ? `ตู้ที่ ${lockerId} เปิดใช้งาน`
          : `อัปเดตสถานะตู้ที่ ${lockerId}`;
      const desc =
        st === "unlocked_wait_open"
          ? "ปลดสลักเรียบร้อย กรุณาเปิดประตูตู้"
          : st === "open"
          ? "ประตูตู้เปิดอยู่ พร้อมสำหรับการใช้งาน"
          : "ซิงค์สถานะตู้กับระบบเรียบร้อยแล้ว";

      await insertIdempotentEvent(supabase, {
        device_id: deviceId,
        client_event_id: clientEventId,
        locker_id: lockerId,
        event_type: "LOCKER_STATE",
        severity: "info",
        title_th: title,
        description_th: desc,
        next_step_th: null,
        metadata: { locker_state: st },
      });

      return jsonResponse({ ok: true });
    }

    case "TAMPER_ALERT": {
      if (!lockerId) {
        return jsonResponse({ error: "Invalid locker_id" }, 422);
      }

      // Clear active OTP immediately and reflect open/tamper state
      await clearLockerOtp(supabase, lockerId);
      await supabase
        .from("lockers")
        .update({ status: "tamper", updated_at: nowIso })
        .eq("id", lockerId)
        .eq("device_id", deviceId);

      const onBoot = body.on_boot === true;
      await insertIdempotentEvent(supabase, {
        device_id: deviceId,
        client_event_id: clientEventId,
        locker_id: lockerId,
        event_type: "TAMPER_ALERT",
        severity: "critical",
        title_th: onBoot
          ? `แจ้งเตือนเปิดตู้ที่ ${lockerId} ขณะไฟดับ`
          : `แจ้งเตือนการเปิดตู้ที่ ${lockerId} โดยไม่ได้รับอนุญาต`,
        description_th: onBoot
          ? "พบประตูตู้เปิดออกหลังไฟฟ้ากลับมาทำงาน ระบบได้ล้างรหัสผ่านเดิมแล้ว"
          : "พบการเปิดประตูขณะอยู่ในสถานะล็อค ระบบได้ยกเลิกรหัสผ่านเดิมแล้ว",
        next_step_th: "กรุณาตรวจสอบสิ่งของภายในตู้และปิดประตูให้สนิท",
        metadata: { on_boot: onBoot },
      });

      return jsonResponse({ ok: true });
    }

    case "LOCKOUT_ALERT": {
      const lockoutSec =
        typeof body.lockout_sec === "number" && body.lockout_sec >= 0
          ? Math.round(body.lockout_sec)
          : 30;
      const attempts =
        typeof body.attempts === "number" && body.attempts >= 0
          ? Math.round(body.attempts)
          : 5;

      await supabase
        .from("lockers")
        .update({ lockout_remaining_sec: lockoutSec, updated_at: nowIso })
        .eq("device_id", deviceId);

      await insertIdempotentEvent(supabase, {
        device_id: deviceId,
        client_event_id: clientEventId,
        locker_id: null,
        event_type: "LOCKOUT_ALERT",
        severity: "warning",
        title_th: `ระงับกดรหัสชั่วคราว ${lockoutSec} วินาที`,
        description_th: `มีการกดรหัสผิดติดต่อกันครบ ${attempts} ครั้งที่แป้นพิมพ์`,
        next_step_th: "ผู้ดูแลระบบสามารถยกเลิกการระงับหรือตรวจสอบบริเวณหน้าตู้",
        metadata: { attempts, lockout_sec: lockoutSec },
      });

      return jsonResponse({ ok: true });
    }

    case "HEARTBEAT": {
      const lockoutSec =
        typeof body.lockout_sec === "number" && body.lockout_sec >= 0
          ? Math.round(body.lockout_sec)
          : 0;

      if (Array.isArray(body.lockers)) {
        for (const item of body.lockers) {
          if (item.id !== 1 && item.id !== 2) continue;
          const st = String(item.state ?? "").trim();
          if (!VALID_STATES.has(st)) continue;

          await supabase
            .from("lockers")
            .update({
              status: st,
              lockout_remaining_sec: lockoutSec,
              updated_at: nowIso,
            })
            .eq("id", item.id)
            .eq("device_id", deviceId);

          if (st === "open" || st === "unlocked_wait_open") {
            await clearLockerOtp(supabase, item.id);
          } else if (st === "locked" && isValidOtp(item.otp)) {
            await upsertLockerOtp(supabase, item.id, item.otp);
          }
        }
      }

      return jsonResponse({ ok: true });
    }

    case "OTP_EXPIRED": {
      if (!lockerId) {
        return jsonResponse({ error: "Invalid locker_id" }, 422);
      }
      await clearLockerOtp(supabase, lockerId);
      await insertIdempotentEvent(supabase, {
        device_id: deviceId,
        client_event_id: clientEventId,
        locker_id: lockerId,
        event_type: "OTP_EXPIRED",
        severity: "info",
        title_th: `รหัสเปิดตู้ที่ ${lockerId} หมดอายุแล้ว`,
        description_th: "รหัสผ่านใช้ครั้งเดียวหมดอายุ 1 นาที ระบบได้ยกเลิกรหัสเดิมแล้ว",
        next_step_th: null,
        metadata: {},
      });
      return jsonResponse({ ok: true });
    }

    case "COMMAND_ACK": {
      const commandId = String(body.command_id ?? "").trim();
      const ackStatus = String(body.ack_status ?? "").trim();
      if (!commandId || !["acknowledged", "executed", "failed"].includes(ackStatus)) {
        return jsonResponse({ error: "Invalid command_id or ack_status" }, 422);
      }

      const { data: existingCmd } = await supabase
        .from("locker_commands")
        .select("id, status, locker_id, command_type, payload")
        .eq("id", commandId)
        .eq("device_id", deviceId)
        .maybeSingle();

      if (!existingCmd) {
        return jsonResponse({ error: "Command not found" }, 404);
      }

      // Idempotent guard: do not overwrite already-terminal executed/failed state
      if (existingCmd.status !== "executed" && existingCmd.status !== "failed") {
        const patch: Record<string, unknown> = {
          status: ackStatus,
          error_code: body.error_code ? String(body.error_code).slice(0, 64) : null,
        };
        if (ackStatus === "acknowledged") {
          patch.acked_at = nowIso;
        } else {
          patch.executed_at = nowIso;
        }
        await supabase.from("locker_commands").update(patch).eq("id", commandId);
      }

      if (ackStatus === "executed") {
        if (existingCmd.command_type === "CLEAR_LOCKOUT") {
          await supabase
            .from("lockers")
            .update({ lockout_remaining_sec: 0, updated_at: nowIso })
            .eq("device_id", deviceId);
        } else if (
          existingCmd.command_type === "SET_OTP" &&
          existingCmd.locker_id != null
        ) {
          const cmdPayload = (existingCmd.payload ?? {}) as Record<string, unknown>;
          const otp = typeof cmdPayload.otp === "string" ? cmdPayload.otp : "";
          const ttlSec =
            typeof cmdPayload.ttl_sec === "number" && cmdPayload.ttl_sec > 0
              ? cmdPayload.ttl_sec
              : 60;
          if (isValidOtp(otp)) {
            const expiresAtIso = new Date(Date.now() + ttlSec * 1000).toISOString();
            await upsertLockerOtp(
              supabase,
              existingCmd.locker_id,
              otp,
              expiresAtIso,
            );
          }
        }

        const isSetOtp = existingCmd.command_type === "SET_OTP";
        await insertIdempotentEvent(supabase, {
          device_id: deviceId,
          client_event_id: clientEventId,
          locker_id: existingCmd.locker_id,
          event_type: "COMMAND_ACK",
          severity: "info",
          title_th: isSetOtp && existingCmd.locker_id != null
            ? `สร้างรหัสใช้ครั้งเดียวสำหรับตู้ที่ ${existingCmd.locker_id}`
            : existingCmd.locker_id != null
            ? `สั่งการตู้ที่ ${existingCmd.locker_id} สำเร็จ`
            : "ดำเนินการคำสั่งระยะไกลสำเร็จ",
          description_th: isSetOtp
            ? "สร้างรหัสผ่าน 4 หลักแบบใช้ครั้งเดียว (อายุ 1 นาที) เรียบร้อยแล้ว"
            : "ตู้ล็อคเกอร์ตอบรับและทำงานตามคำสั่งเรียบร้อยแล้ว",
          next_step_th: null,
          metadata: {
            command_id: commandId,
            command_type: existingCmd.command_type,
          },
        });
      }

      return jsonResponse({ ok: true });
    }

    default:
      return jsonResponse({ error: "Unsupported event_type" }, 422);
  }
});
