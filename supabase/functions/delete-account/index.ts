// Edge Function delete-account（docs/06 §7、§10）
// App 帶使用者剛以 Email 驗證碼取得的 session 呼叫。確認 JWT 的 amr 有 10 分鐘內的 otp 後，
// 以 service role：處理資料（_delete_account）→ 刪除大頭貼 → 刪除 auth 使用者。
// SUPABASE_URL、SUPABASE_SERVICE_ROLE_KEY 由平台自動提供。

import { createClient } from "npm:@supabase/supabase-js@2.45.4";
import { decodeJwtPayload, hasRecentOtp } from "./reauth.ts";

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method not allowed" }, 405);

  const jwt = req.headers.get("Authorization")?.replace(/^Bearer\s+/i, "");
  if (!jwt) return json({ error: "NOT_AUTHENTICATED" }, 401);

  const db = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    { auth: { persistSession: false } },
  );

  // 向 Auth 伺服器確認 token 有效、使用者存在
  const { data: userData, error: userError } = await db.auth.getUser(jwt);
  const user = userData?.user;
  if (userError || !user) return json({ error: "NOT_AUTHENTICATED" }, 401);

  // 只接受剛以 Email 驗證碼驗證過的 session（密碼、Google、Apple 登入的都不行）
  const claims = decodeJwtPayload(jwt);
  if (claims?.sub !== user.id || !hasRecentOtp(claims?.amr, Math.floor(Date.now() / 1000))) {
    return json({ error: "REAUTH_REQUIRED" }, 403);
  }

  // 1. 資料：取消預約、店家停止公開、匿名化、刪除裝置與通知
  const { error: rpcError } = await db.rpc("_delete_account", { p_caller: user.id });
  if (rpcError) {
    console.error("_delete_account failed", rpcError);
    return json({ error: "UNKNOWN" }, 500);
  }

  // 2. 大頭貼（avatars/<user_id>/...）；失敗不中斷，只是留下檔案
  try {
    const { data: files } = await db.storage.from("avatars").list(user.id);
    const paths = (files ?? []).map((f) => `${user.id}/${f.name}`);
    if (paths.length > 0) await db.storage.from("avatars").remove(paths);
  } catch (e) {
    console.error("avatar cleanup failed", e);
  }

  // 3. 刪除登入帳號（profile 保留匿名化的一列）
  const { error: deleteError } = await db.auth.admin.deleteUser(user.id);
  if (deleteError) {
    console.error("deleteUser failed", deleteError);
    return json({ error: "UNKNOWN" }, 500);
  }

  return json({ ok: true });
});
