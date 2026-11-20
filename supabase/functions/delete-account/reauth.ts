// 刪除帳號前的身分確認（docs/06 §7、§10）：JWT 的 amr 必須有 10 分鐘內的 Email 驗證碼（otp）紀錄。

export const REAUTH_MAX_AGE_SECONDS = 10 * 60;

type AmrEntry = { method?: unknown; timestamp?: unknown };

/** 解出 JWT 的 payload（簽章已由平台與 auth.getUser 驗證過，這裡只讀內容）。 */
export function decodeJwtPayload(jwt: string): Record<string, unknown> | null {
  const part = jwt.split(".")[1];
  if (!part) return null;
  try {
    const base64 = part.replace(/-/g, "+").replace(/_/g, "/");
    const padded = base64 + "=".repeat((4 - (base64.length % 4)) % 4);
    const text = new TextDecoder().decode(
      Uint8Array.from(atob(padded), (c) => c.charCodeAt(0)),
    );
    return JSON.parse(text);
  } catch {
    return null;
  }
}

/** amr 中是否有 [maxAgeSeconds] 內的 otp 驗證。 */
export function hasRecentOtp(
  amr: unknown,
  nowSeconds: number,
  maxAgeSeconds = REAUTH_MAX_AGE_SECONDS,
): boolean {
  if (!Array.isArray(amr)) return false;
  return amr.some((entry: AmrEntry) =>
    entry?.method === "otp" &&
    typeof entry.timestamp === "number" &&
    entry.timestamp <= nowSeconds + 60 && // 容許些微時鐘誤差
    nowSeconds - entry.timestamp <= maxAgeSeconds
  );
}
