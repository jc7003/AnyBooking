# 06 後端函式規格

## 1. 共通規則

- 所有 RPC 都是 `security definer`、`set search_path = public`，函式開頭以 `auth.uid()` 取得呼叫者，未登入一律回傳 `NOT_AUTHENTICATED`
- 錯誤以 `raise exception using errcode = 'P0001', message = '<錯誤碼>'` 拋出，App 端解析 message 對應到中文提示
- 改變預約狀態的函式一律：`select ... for update` 鎖定 → 檢查狀態 → 更新 → 寫入 `booking_events`
- 時間參數一律傳 ISO 8601 含時區的 `timestamptz`；日期參數為店家時區的 `date`

### 錯誤碼

| 錯誤碼 | App 顯示 |
|---|---|
| `NOT_AUTHENTICATED` | 請重新登入 |
| `NOT_ALLOWED` | 你沒有權限執行此操作 |
| `NOT_FOUND` | 找不到資料 |
| `SERVICE_NOT_AVAILABLE` | 此服務目前無法預約 |
| `INVALID_SLOT` | 時段不正確 |
| `OUT_OF_WINDOW` | 此日期尚未開放預約 |
| `CUTOFF_PASSED` | 已超過此時段的預約截止時間 |
| `SLOT_UNAVAILABLE` | 此時段已被預約，請選擇其他時段 |
| `DAILY_LIMIT_REACHED` | 你已達此店家當日的預約上限 |
| `BLOCKED` | 目前無法預約此店家 |
| `INVALID_STATE` | 此預約狀態已變更，請重新整理 |
| `REASON_REQUIRED` | 請填寫原因 |
| `INVALID_INPUT` | 輸入資料不正確 |
| `REAUTH_REQUIRED` | 驗證已逾時，請重新取得驗證碼（刪除帳號，§7） |

App 端自行判斷（不是後端錯誤碼）：

| 情況 | App 顯示 |
|---|---|
| 網路連線失敗、逾時 | 網路連線異常，請檢查網路後再試一次 |
| 其他無法辨識的錯誤 | 發生錯誤，請稍後再試 |
| 登入：Email 或密碼錯誤 | Email 或密碼錯誤 |
| 註冊：Email 已被使用 | 此 Email 已經註冊，請直接登入 |
| 註冊：密碼太弱 | 密碼至少需要 6 個字元 |
| 重設密碼：新密碼與舊密碼相同（`same_password`） | 新密碼不能與目前的密碼相同 |
| 登入：尚未完成 Email 驗證 | 重新寄送驗證碼並進入 S02a（不顯示錯誤，[09 §3.9](09-screens.md)） |
| 驗證碼錯誤或已過期 | 驗證碼錯誤或已過期，請重新輸入或重新寄送 |
| 寄送太頻繁（Auth 的寄信頻率限制） | 操作太頻繁，請稍後再試 |

## 2. 時段查詢

### `get_available_slots(p_shop_id, p_service_id, p_date) → jsonb`
### `get_available_dates(p_shop_id, p_service_id, p_month) → jsonb`
見 [05 時段計算](05-slot-algorithm.md)。

## 3. 預約操作

### `create_booking(p_shop_id uuid, p_service_id uuid, p_starts_at timestamptz, p_note text) → bookings`
1. 檢查呼叫者不是此店擁有者（`NOT_ALLOWED`）
2. 呼叫內部函式 `_check_slot`（與時段查詢共用），對應錯誤碼：
   `SERVICE_NOT_AVAILABLE`、`BLOCKED`、`INVALID_SLOT`、`OUT_OF_WINDOW`、`CUTOFF_PASSED`、`SLOT_UNAVAILABLE`、`DAILY_LIMIT_REACHED`
3. 每日上限檢查前，以 `pg_advisory_xact_lock(hashtext(shop_id || customer_id || date))` 鎖住，避免同一位客人同時送出兩筆
4. INSERT，寫入快照欄位：
   - `ends_at = starts_at + duration`
   - `blocked_until = ceil_to_30min(ends_at + buffer)`
   - `expires_at = least(now() + confirm_timeout_hours, starts_at)`
5. 捕捉 exclusion violation（SQLSTATE `23P01`）→ `SLOT_UNAVAILABLE`
6. 若沒有對話，建立 `conversations`
7. 寫入 `booking_events(event='created')`
8. 回傳新預約

### 狀態轉換的共通規則（`confirm_booking`、`reject_booking`、`cancel_booking`、`mark_no_show`）
- 以 `select ... for update` 鎖住預約；預約不存在，或呼叫者既不是該預約的客人也不是該店擁有者 → `NOT_FOUND`（不透露預約是否存在）
- 客人呼叫只有店家能做的操作 → `NOT_ALLOWED`
- 先檢查狀態與時間（`INVALID_STATE`），再檢查原因（`REASON_REQUIRED`）
- 原因去除前後空白，空字串視為未填；有填時寫入 `booking_events.payload = {"reason": "..."}`
- 進入終止狀態（`rejected`、`cancelled`、`no_show`）時設定 `closed_at`
- 每次轉換寫一筆 `booking_events`，含 `actor`、`actor_id`、`from_status`、`to_status`
- 內部版本 `_confirm_booking` 等接受 `p_caller`、`p_now`，供測試注入，不開放給 App

### `confirm_booking(p_booking_id uuid) → bookings`
- 呼叫者必須是店家擁有者
- 狀態必須是 `pending`，且 `now() < expires_at`，否則 `INVALID_STATE`
- 設定 `status='confirmed'`、`confirmed_at=now()`；event `confirmed`

### `reject_booking(p_booking_id uuid, p_reason text) → bookings`
- 呼叫者必須是店家擁有者；狀態必須是 `pending`，且 `now() < expires_at`（[04 §2](04-booking-state-machine.md) T3）
- 設定 `status='rejected'`、`cancelled_by='merchant'`、`cancel_reason`、`closed_at`；event `rejected`

### `cancel_booking(p_booking_id uuid, p_reason text) → bookings`
- 客人：狀態為 `pending` 或 `confirmed`，且 `now() < starts_at`；原因選填
- 店家：狀態為 `confirmed`，且 `now() < starts_at`；**原因必填**（`REASON_REQUIRED`）。店家要回絕待確認的預約應使用 `reject_booking`
- 設定 `status='cancelled'`、`cancelled_by`、`cancel_reason`、`closed_at`；event `cancelled`

### `mark_no_show(p_booking_id uuid) → bookings`
- 呼叫者必須是店家擁有者
- 狀態為 `confirmed` 或 `completed`，且 `starts_at <= now() < ends_at + 48 小時`
- 設定 `status='no_show'`、`closed_at`；event `no_show`

## 4. 請假

### `preview_time_off(p_starts_at timestamptz, p_ends_at timestamptz) → jsonb`
- 回傳期間內會受影響的預約（`pending`、`confirmed`，尚未開始，且服務時間 `[starts_at, ends_at)` 與請假重疊；緩衝時間不算）
- 只讀取，不寫入
- 回傳依開始時間排序的陣列：`[{ "id", "customer_id", "customer_name", "service_name", "starts_at", "ends_at", "status" }]`（`customer_name` 為 `display_name`，可能是空字串）
- 檢查與 `create_time_off` 相同（第 1 點）

### `create_time_off(p_starts_at, p_ends_at, p_reason text, p_message_to_customers text) → jsonb`
1. 呼叫者必須擁有店家（`NOT_ALLOWED`）；`p_ends_at > p_starts_at`；`p_starts_at` 不可早於現在（容許 5 分鐘誤差，避免網路延遲；App 選「今天」時以現在時間為開始）。違反時 `INVALID_INPUT`
2. 鎖定所有受影響的預約（範圍同 `preview_time_off`；已經開始的預約不受影響）
3. 若有受影響的預約，`p_message_to_customers` 必填（`REASON_REQUIRED`），去除前後空白後最多 1000 字（`INVALID_INPUT`）
4. 將受影響的預約全部改為 `cancelled`、`cancelled_by='merchant'`、`cancel_reason = p_message_to_customers`、`closed_at = now`；event `cancelled`，payload `{"reason": <訊息>, "source": "time_off"}`
5. INSERT `time_off`（`reason` 選填，只給店家自己看）
6. 回傳 `{ "time_off_id": ..., "cancelled_booking_ids": [...] }`

整個流程在**同一個交易**內完成。預覽與建立之間若有新預約，以建立當下的狀態為準（一併取消）。流程設計見 [08](08-chat-and-time-off.md)。

### 刪除請假
店家可以直接 DELETE 尚未開始的 `time_off`（RLS 允許），刪除後時段自動恢復可預約。

## 5. 對話

### `send_message(p_conversation_id uuid, p_body text) → messages`
- 呼叫者必須是對話參與者（客人本人或該店擁有者），否則 `NOT_FOUND`（不透露對話是否存在）
- 內容去除前後空白後須為 1～1000 字，否則 `INVALID_INPUT`
- 客人被該店封鎖 → `BLOCKED`（店家仍可傳訊息給被封鎖的客人）
- 對話的 `party_deleted_at` 不為 null（任一方已刪除帳號）→ `NOT_ALLOWED`
- 更新 `conversations.last_message_at`、`last_message_preview`（內容前 100 字），並把**發送者自己**的 `*_last_read_at` 設為同一時間（自己的訊息不算未讀）
- 新增通知給對方（type `new_message`，文案見 [07 §1](07-notifications-calendar.md)）

> 也可以讓 App 直接 INSERT `messages`（RLS 限制），再由 trigger 處理後續。**統一用 RPC 比較單純**，建議採用 RPC。

### `mark_conversation_read(p_conversation_id uuid) → void`
- 依呼叫者身分更新 `customer_last_read_at` 或 `merchant_last_read_at` 為現在
- 不是參與者 → `NOT_FOUND`

### `get_or_create_conversation(p_shop_id uuid) → conversations`
- 客人使用：只有在客人與店家**曾經有過預約**（任何狀態）時才能建立，否則 `NOT_ALLOWED`
- 店家不能對自己的店呼叫（`NOT_ALLOWED`）；店家找客人的對話直接查表（RLS）
- 被封鎖的客人仍可取得對話（看得到歷史訊息），只是不能發送

### `hide_conversation(p_conversation_id uuid) → text`（移除對話，[08 §1.8](08-chat-and-time-off.md)）
- 呼叫者必須是對話參與者，否則 `NOT_FOUND`
- 對方已刪除帳號（`party_deleted_at` 不為 null）→ **刪除整個對話**（訊息一併刪除），回傳 `'deleted'`
- 其他情況 → 只隱藏自己這一方：設定自己的 `*_hidden_at` 與 `*_last_read_at` 為現在（隱藏前的訊息不再算未讀），回傳 `'hidden'`
- 已隱藏的對話再呼叫一次：更新隱藏時間，不會出錯

以上四個函式都需要登入（`NOT_AUTHENTICATED`），內部函式接受 `p_caller`、`p_now` 以便測試。

### 系統訊息（`on_booking_event` trigger，[04 §3](04-booking-state-machine.md)）
- 與通知同一個 trigger：依事件寫入一則 `kind = 'system'`、帶 `booking_id` 的訊息，文案集中在 `render_system_message()`
- 對話不存在時自動建立（一般由 `create_booking` 建立）
- 更新 `last_message_at`、`last_message_preview`；事件的操作者（`actor` 為 customer／merchant）那一方同時更新已讀時間，自己的操作不算未讀；`system` 事件雙方都算未讀
- 不寫系統訊息的事件：`completed`、`no_show`、`expiring_soon`、`reminded_24h`、`reminded_1h`
- 系統訊息不產生 `new_message` 通知（預約通知已經涵蓋）

## 6. 通知與裝置

### `register_device(p_fcm_token text, p_platform text) → void`
- `upsert`：token 已存在但屬於其他使用者時，改為屬於目前使用者（同一支手機換帳號登入）

### `unregister_device(p_fcm_token text) → void`
- 登出時呼叫

### `mark_notifications_read(p_ids bigint[]) → void`
- 傳入空陣列代表全部標為已讀
- 只更新呼叫者自己、尚未讀過的通知（`read_at is null`）

`register_device`、`unregister_device`、`mark_notifications_read` 都需要登入（`NOT_AUTHENTICATED`）；`p_platform` 不是 `ios`／`android`、token 為空 → `INVALID_INPUT`。`unregister_device` 只刪除屬於呼叫者的 token。

## 7. 帳號

刪除帳號只能經由 Edge Function `delete-account`（§10），App 不能直接呼叫 SQL 函式，以便在伺服器端確認使用者剛輸入過 Email 驗證碼。

流程：
1. App 以 `signInWithOtp(email, shouldCreateUser: false)` 寄驗證碼到登入的 Email（Supabase「Magic Link」範本改用 `{{ .Token }}`，範本存在 `supabase/templates/magic_link.html`）
2. 使用者輸入驗證碼 → App `verifyOTP(type: email)`，取得新的 session，其 JWT 的 `amr` 含 `{"method": "otp", "timestamp": <驗證時間>}`
3. App 帶這個 session 呼叫 `delete-account`

適用所有登入方式（Email、Google、Apple）：驗證碼寄到帳號的 Email。

### `_delete_account(p_caller uuid, p_now timestamptz) → uuid[]`
- 只授權給 `service_role`（`revoke execute ... from public, anon, authenticated`），只有 `delete-account` 能呼叫；不提供 `auth.uid()` 的公開版本
1. 尚未開始（`starts_at > p_now`）的 `pending`、`confirmed` 預約（作為客人或店家擁有者皆是）：
   - 先改為 `cancelled`（`cancelled_by='system'`）並寫入 `cancelled` 事件（actor `system`），由 trigger 通知對方「預約已取消（對方帳號已刪除）」並寫系統訊息「對方帳號已刪除，預約已取消」（[04](04-booking-state-machine.md) T11）
   - 再把這些系統訊息的 `booking_id` 設為 null，然後**刪除這些預約**（`booking_events` 隨之刪除），對方的預約列表不再顯示
   - 已開始、已結束的預約保留，對方看到的名稱是「已刪除的使用者」
2. 若擁有店家：`is_published=false`
3. 自己參與的所有對話（作為客人，或自己店的對話）：設定 `party_deleted_at`，並寫入系統訊息「對方已刪除帳號，無法再傳送訊息」（雙方都算未讀）；之後 `send_message` 一律 `NOT_ALLOWED`
4. 匿名化 profile：`display_name='已刪除的使用者'`，清除 phone、avatar_path，設定 `deleted_at`
5. 刪除 devices，以及自己的 notifications（步驟 1 也會寫給自己，一併刪除）
- 再呼叫一次（profile 已有 `deleted_at`）不會出錯：沒有預約可移除，已設定 `party_deleted_at` 的對話不再寫系統訊息
- 回傳被移除的預約 id 陣列

> 過去的預約與對話紀錄保留（對方仍需看到歷史），但個資已匿名化。

## 8. Trigger

| Trigger | 時機 | 動作 |
|---|---|---|
| `on_auth_user_created` | `auth.users` AFTER INSERT | 建立 `profiles`；`display_name` 取 metadata 的 `full_name` 或 `name`，都沒有則為 `''` |
| `on_shop_created` | `shops` AFTER INSERT | 建立預設 `shop_settings`、產生 `share_code` |
| `on_booking_event` | `booking_events` AFTER INSERT | 依事件寫入 `notifications` 與系統 `messages`（見 [04 §3](04-booking-state-machine.md)） |
| `set_updated_at` | 各表 BEFORE UPDATE | 更新 `updated_at` |

## 9. 排程任務（pg_cron）

| 名稱 | 頻率 | 動作 |
|---|---|---|
| `expire_pending_bookings` | 每分鐘 | `pending` 且 `expires_at <= now()` → `expired`，event `expired` |
| `complete_finished_bookings` | 每 5 分鐘 | `confirmed` 且 `ends_at <= now()` → `completed`，event `completed` |
| `notify_expiring_soon` | 每 5 分鐘 | `pending` 且 `expires_at - now() <= 1h`，且 `expires_at - created_at > 1h` → event `expiring_soon`（唯一索引保證只發一次） |
| `send_reminders` | 每 5 分鐘 | `confirmed` 且開始前 ≤ 24h → `reminded_24h`（若下單時已不足 24h 則跳過）；開始前 ≤ 1h → `reminded_1h` |
| `cleanup_old_notifications` | 每天 03:00 | 刪除 90 天前的已讀通知 |

- 每個排程本身都是一個 SQL 函式，方便測試；排程只負責呼叫
- 處理時使用 `for update skip locked`，避免與 RPC 互相等待
- 函式接受 `p_now timestamptz default now()`，回傳處理的筆數；只給 pg_cron 呼叫，不開放給 App
- 事件的 `actor = 'system'`、`actor_id = null`
- `expire_pending_bookings` 設定 `closed_at = p_now`；`completed` 不是終止狀態，不設定 `closed_at`
- `notify_expiring_soon`、`send_reminders` 只處理 `expires_at`／`starts_at` 還在未來的預約；寫入事件時 `on conflict do nothing`（唯一索引 `booking_events_reminder_once`）
- `send_reminders`：開始前已不足 1 小時才被處理到（例如很晚才確認）時，只發 `reminded_1h`，不補發 `reminded_24h`
- pg_cron 以 UTC 計時：`cleanup_old_notifications` 排在 `0 19 * * *`（台北 03:00）

## 10. Edge Functions

### `send-push`
- 觸發：`notifications` AFTER INSERT 的 trigger，以 `pg_net`（`net.http_post`）呼叫 Edge Function，body 與 Supabase Database Webhook 相同：`{ "type": "INSERT", "table": "notifications", "record": {...} }`
  - 呼叫網址與共享密鑰存在 Supabase Vault：`send_push_url`、`send_push_secret`（每個環境各自設定，不寫在 migration）；**未設定時 trigger 不呼叫**（例如跑 pgTAP 時）
  - 不用 Dashboard 建立 Database Webhook，因為那樣網址會寫死在資料庫裡，無法用 migration 管理三個環境
  - Edge Function 關閉 JWT 驗證（`verify_jwt = false`），改以 header `x-webhook-secret` 比對共享密鑰
- 流程：
  1. 以 service role 查詢 `devices where user_id = record.user_id`
  2. 以 FCM HTTP v1 API 發送，payload：
     ```json
     {
       "notification": { "title": "...", "body": "..." },
       "data": { "route": "/bookings/<id>", "type": "booking_confirmed", "notification_id": "123" },
       "apns": { "payload": { "aps": { "sound": "default", "badge": 1 } } }
     }
     ```
  3. 回應 `UNREGISTERED` 或 `INVALID_ARGUMENT` → 刪除該 token
  4. 更新 `notifications.push_sent_at`
- Secrets：`FCM_SERVICE_ACCOUNT`（JSON，專案 ID 取自其中的 `project_id`）、`PUSH_WEBHOOK_SECRET`（與 Vault 的 `send_push_secret` 相同）
- `data` 一律是字串（FCM 規定），`notification_id` 轉成字串

### `delete-account`
- 開啟 JWT 驗證（`verify_jwt = true`），由 App 帶使用者的 session 呼叫（流程見 §7）
- 檢查 JWT 的 `amr`：必須有 `method = "otp"` 且 `timestamp` 在 10 分鐘內；否則回應 403 `{"error": "REAUTH_REQUIRED"}`，不做任何刪除
  - 只用密碼、Google、Apple 登入的 session，或驗證碼驗證超過 10 分鐘，都不能刪除
- 通過後以 service role：
  1. 呼叫 `_delete_account(使用者 id, now())`
  2. 刪除該使用者在 Storage 的大頭貼（[03](03-database.md)）
  3. `auth.admin.deleteUser`
- 成功回應 200 `{"ok": true}`；App 收到後登出並回到 S02

## 11. 店家設定

### `save_business_hours(p_hours jsonb) → setof business_hours`
- `p_hours`：整週的時段陣列 `[{"weekday": 1, "open_time": "10:00", "close_time": "12:00"}, …]`；空陣列 = 全部公休
- 呼叫者的店家（`shops.owner_id = auth.uid()`）；沒有店家 → `NOT_FOUND`
- 在同一個交易中刪除該店家所有 `business_hours`，再新增 `p_hours`
- 格式錯誤、不在 :00／:30、結束不晚於開始、同一天重疊（exclusion constraint）→ `INVALID_INPUT`，整筆不變
- 回傳新增後的全部時段
