// FCM HTTP v1 訊息內容（docs/06 §10）。純函式，不呼叫外部服務。

export type NotificationRecord = {
  id: number;
  user_id: string;
  type: string;
  title: string;
  body: string;
  data: Record<string, unknown> | null;
};

/** 發給單一 token 的 FCM message。data 的值一律是字串（FCM 規定）。 */
export function buildMessage(record: NotificationRecord, token: string) {
  const data: Record<string, string> = {
    type: record.type,
    notification_id: String(record.id),
  };
  for (const [key, value] of Object.entries(record.data ?? {})) {
    if (value !== null && value !== undefined) data[key] = String(value);
  }
  return {
    token,
    notification: { title: record.title, body: record.body },
    data,
    android: { priority: "high" },
    apns: { payload: { aps: { sound: "default", badge: 1 } } },
  };
}

/** FCM 回應這些錯誤時，token 已失效，要從 devices 刪除 */
export function isInvalidToken(status: number, errorBody: unknown): boolean {
  if (status !== 404 && status !== 400) return false;
  const details = (errorBody as { error?: { details?: { errorCode?: string }[] } })
    ?.error?.details ?? [];
  return details.some((d) =>
    d.errorCode === "UNREGISTERED" || d.errorCode === "INVALID_ARGUMENT"
  );
}
