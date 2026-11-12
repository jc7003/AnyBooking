// Edge Function send-push（docs/06 §10、docs/02 §3）
// 由 notifications AFTER INSERT 的 trigger 以 pg_net 呼叫；body 與 Database Webhook 相同。
// Secrets：FCM_SERVICE_ACCOUNT、PUSH_WEBHOOK_SECRET
// SUPABASE_URL、SUPABASE_SERVICE_ROLE_KEY 由平台自動提供。

import { createClient } from "npm:@supabase/supabase-js@2.45.4";
import { getAccessToken, parseServiceAccount, sendMessage } from "./fcm.ts";
import { buildMessage, isInvalidToken, type NotificationRecord } from "./message.ts";

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });

Deno.serve(async (req) => {
  const secret = Deno.env.get("PUSH_WEBHOOK_SECRET");
  if (!secret || req.headers.get("x-webhook-secret") !== secret) {
    return json({ error: "unauthorized" }, 401);
  }

  let payload: { type?: string; table?: string; record?: NotificationRecord };
  try {
    payload = await req.json();
  } catch {
    return json({ error: "invalid body" }, 400);
  }
  const record = payload.record;
  if (payload.type !== "INSERT" || payload.table !== "notifications" || !record?.user_id) {
    return json({ error: "unexpected payload" }, 400);
  }

  const db = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    { auth: { persistSession: false } },
  );

  const { data: devices, error } = await db
    .from("devices")
    .select("fcm_token")
    .eq("user_id", record.user_id);
  if (error) return json({ error: error.message }, 500);
  if (!devices || devices.length === 0) return json({ sent: 0, removed: 0 });

  let sa, accessToken;
  try {
    sa = parseServiceAccount(Deno.env.get("FCM_SERVICE_ACCOUNT"));
    accessToken = await getAccessToken(sa);
  } catch (e) {
    console.error(e);
    return json({ error: String(e) }, 500);
  }

  let sent = 0;
  const invalid: string[] = [];
  for (const { fcm_token } of devices) {
    const res = await sendMessage(sa, accessToken, buildMessage(record, fcm_token));
    if (res.status === 200) {
      sent++;
    } else if (isInvalidToken(res.status, res.body)) {
      invalid.push(fcm_token);
    } else {
      console.error("FCM send failed", res.status, JSON.stringify(res.body));
    }
  }

  if (invalid.length > 0) {
    await db.from("devices").delete().in("fcm_token", invalid);
  }
  if (sent > 0) {
    await db.from("notifications")
      .update({ push_sent_at: new Date().toISOString() })
      .eq("id", record.id);
  }
  return json({ sent, removed: invalid.length });
});
