# 07 通知與行事曆

## 1. 通知類型

| type | 接收者 | 標題 | 內文範例 | 點擊後前往 |
|---|---|---|---|---|
| `booking_created` | 店家 | 新預約待確認 | 王小明 預約 11/14（五）14:00 剪髮，請於 11/14 02:00 前確認 | 預約詳情 |
| `booking_confirmed` | 客人 | 預約已確認 | 阿哲理髮 已確認 11/14（五）14:00 剪髮 | 預約詳情 |
| `booking_rejected` | 客人 | 預約未成立 | 阿哲理髮 無法接受 11/14（五）14:00 的預約：<原因> | 預約詳情 |
| `booking_expired` | 客人 | 預約已失效 | 店家未於期限內回應，11/14（五）14:00 的時段已釋放 | 店家頁（方便重新預約） |
| `booking_cancelled` | 對方 | 預約已取消 | 王小明 已取消 11/14（五）14:00 剪髮 | 預約詳情 |
| `booking_cancelled_time_off` | 客人 | 店家臨時休息 | 阿哲理髮 11/14 臨時休息，你的預約已取消：<店家訊息> | 對話 |
| `booking_expiring_soon` | 店家 | 預約即將逾時 | 王小明 的預約將在 1 小時後失效，請盡快確認 | 預約詳情 |
| `reminder_24h` | 客人 | 明天有預約 | 明天 14:00 阿哲理髮 剪髮 | 預約詳情 |
| `reminder_1h` | 客人 | 預約即將開始 | 14:00 阿哲理髮 剪髮，地址：… | 預約詳情 |
| `new_message` | 對方 | <寄件者名稱> | <訊息前 50 字> | 對話 |

- 時間一律以**店家時區**格式化，格式 `M/d（E）HH:mm`（`booking_created` 的確認期限用 `M/d HH:mm`）
- 文案集中在 SQL 函式 `render_notification()`，修改時只改一處
- 客人名稱取 `profiles.display_name`，空字串時顯示「客人」

### 1.1 事件 → 通知（`booking_events` trigger）

| event | 條件 | type | 接收者 | `data.route` |
|---|---|---|---|---|
| `created` | | `booking_created` | 店家擁有者 | `/merchant/bookings/<id>` |
| `confirmed` | | `booking_confirmed` | 客人 | `/bookings/<id>` |
| `rejected` | | `booking_rejected` | 客人 | `/bookings/<id>` |
| `expired` | | `booking_expired` | 客人 | `/shops/<shop_id>` |
| `cancelled` | actor = customer | `booking_cancelled` | 店家擁有者 | `/merchant/bookings/<id>` |
| `cancelled` | actor = merchant，`payload.source = 'time_off'` | `booking_cancelled_time_off` | 客人 | `/chats/<conversation_id>` |
| `cancelled` | actor = merchant（其他） | `booking_cancelled` | 客人 | `/bookings/<id>` |
| `cancelled` | actor = system（帳號刪除） | `booking_cancelled` | 對方（客人或店家擁有者），內文結尾加「（對方帳號已刪除）」 | 無（預約隨後被刪除） |
| `expiring_soon` | | `booking_expiring_soon` | 店家擁有者 | `/merchant/bookings/<id>` |
| `reminded_24h` | | `reminder_24h` | 客人 | `/bookings/<id>` |
| `reminded_1h` | | `reminder_1h` | 客人 | `/bookings/<id>` |
| `completed`、`no_show` | | （不通知） | | |

- `notifications.data`：`{ "route": "...", "booking_id": "<id>" }`
- 沒有原因（`payload.reason`）時，`booking_rejected`、`booking_cancelled` 的內文省略「：<原因>」；店家沒有地址時，`reminder_1h` 省略「，地址：…」
- 系統訊息（寫入 `messages`）由同一個 trigger 產生，見 [06 §5](06-backend-functions.md)

### 1.2 `new_message`（`send_message` 產生）
- 標題：寄件者名稱。客人寄出 → 客人的 `display_name`（空字串時「客人」）；店家寄出 → 店名
- 內文：訊息前 50 字，超過時加「…」
- 接收者：對方（客人寄出 → 店家擁有者；店家寄出 → 客人）
- `data`：`{ "route": "/chats/<conversation_id>", "conversation_id": "<id>" }`
- 對方正在該聊天室（App 前景）時，App 不顯示前景橫幅（推播仍會送出）

## 2. App 端推播處理

### 2.1 Token 管理
- 登入成功後：要求通知權限 → 取得 FCM token → `register_device`
- 監聽 `onTokenRefresh` → 再呼叫一次 `register_device`
- 登出：`unregister_device` → 刪除本機 token
- iOS：需要在 Firebase 上傳 APNs Auth Key（.p8），並在 Xcode 開啟 Push Notifications 與 Background Modes → Remote notifications

### 2.2 收到推播

| App 狀態 | 行為 |
|---|---|
| 前景 | 不跳系統通知，改用 App 內橫幅（SnackBar，含「查看」按鈕依 `data.route` 導航）；相關資料由 Realtime 重新整理 |
| 背景 / 關閉 | 系統顯示通知；點擊後依 `data.route` 用 go_router 導航 |
| 冷啟動點擊 | `getInitialMessage()` 取得資料，啟動完成後導航 |

- 推播是「提示」，**資料以伺服器為準**：進入畫面時一律重新查詢，不依賴推播內容

### 2.3 App 內通知中心
- 讀取 `notifications` 表，依時間倒序，支援分頁
- 未讀數顯示在鈴鐺圖示的徽章；鈴鐺放在客人「首頁」（C01）與店家「今日」（M02）的 AppBar，點擊進入 S04（底部導覽列沒有通知分頁）
- 點擊一則通知：標為已讀，依 `data.route` 導航
- 以 Realtime 訂閱 `notifications`（`user_id = 自己`）即時更新

### 2.4 通知設定（S11，[09 §3.12](09-screens.md)）
- 只顯示這支手機的推播權限狀態（Firebase `getNotificationSettings`），不在資料庫存偏好；不分類型開關
- 權限從關閉變成開啟時（回到前景時檢查），重新執行 §2.1 的註冊流程
- 開啟系統設定頁使用 App 已有的「開啟本 App 設定頁」功能（`device_calendar_plus` 的 `openAppSettings`，不另外加套件）

## 3. 行事曆同步

### 3.1 首次詢問
- 時機：客人**第一次預約成功送出後**（狀態 pending），在完成畫面中詢問：
  > 預約確認後，要自動加入手機行事曆嗎？ [自動加入] [不用了]
- 選「自動加入」→ 要求行事曆權限
  - 允許 → `calendar_auto_sync = true`
  - 拒絕 → `calendar_auto_sync = false`，提示可以到系統設定開啟
- 選「不用了」→ `calendar_auto_sync = false`
- 店家：第一次確認預約時，以相同方式詢問
- 偏好存在**本機**（`shared_preferences`），因為行事曆屬於這支手機；設定頁可以修改
  - `calendar_auto_sync`：未設定（null）＝還沒問過；客人 C06、店家第一次確認成功後，只有在未設定時才詢問
  - `calendar_id`：寫入的行事曆；未設定＝裝置預設行事曆
- 拒絕權限的提示：「需要行事曆權限才能自動加入，可以到系統設定開啟」＋ [前往設定]（`openAppSettings`）
- 一支手機只有一個偏好：同一個帳號同時是客人與店家時，自己的預約與自己店的預約都會同步（各自用 §3.3 的標題）

### 3.2 同步邏輯（`CalendarSyncService`）

本機保存對照表：
```
calendar_sync_map: { "<booking_id>": { "event_id": "...", "starts_at": "...", "synced_at": "..." } }
```

觸發時機：
1. App 啟動
2. App 回到前景（`AppLifecycleState.resumed`）
3. 收到預約相關推播時（前景）
4. 使用者在 App 內執行確認、取消等操作後

流程：
```
if (沒有行事曆權限) return

目標 = 我的預約 where status = confirmed and ends_at > now()
         （客人：自己的預約；店家：自己店的預約）

for b in 目標:
  if b.id 不在對照表:
    if calendar_auto_sync     → 新增行事曆事件，記錄 event_id
    （未啟用自動同步時不新增，只處理對照表中手動加入的事件）
  else if starts_at 不一致    → 更新事件（改期）
for id in 對照表:
  if id 不在目標中:
    if 該預約已結束（ends_at <= now）→ 只移除對照表，保留行事曆事件
    else（已取消等）              → 刪除行事曆事件，移除對照表
  若行事曆事件已被使用者手動刪除 → 只移除對照表，不再自動新增
```

> 「使用者手動刪除就不再新增」：用對照表中的 `user_removed: true` 標記，避免使用者刪掉後又被加回來。

實作補充：
- 對照表存在 `shared_preferences` 的 `calendar_sync_map`（JSON）；每筆另記 `manual: true` 表示是 §3.6 手動加入
- 判斷使用者手動刪除：以 `getEvent(event_id)` 查不到，或事件狀態為已取消
- 觸發時機的實作：App 啟動（登入後）、回到前景、預約的 Realtime 變更（涵蓋前景收到推播、自己在 App 內確認／取消、對方的操作）
- 關閉自動同步後：不再新增事件；已在對照表中的事件仍會在改期時更新、取消時刪除
- 沒有權限或同步失敗時不顯示錯誤（下次觸發再試），只記錄 log

### 3.3 事件內容

| 欄位 | 客人端 | 店家端 |
|---|---|---|
| 標題 | `剪髮 @ 阿哲理髮` | `剪髮 - 王小明` |
| 時間 | `starts_at` ～ `ends_at`（不含緩衝） | 同左 |
| 地點 | 店家地址 | — |
| 備註 | 店家電話、App 內預約連結 | 客人備註、App 內預約連結 |

> App 內預約連結需要 deep link（M8 8.3），在那之前備註只放電話／客人備註。
| 提醒 | 1 小時前 | 不設定 |

### 3.4 寫入哪個行事曆
- 預設：裝置的預設行事曆
- 設定頁可以選擇其他行事曆（`device_calendar_plus` 的 `listCalendars`，排除唯讀的行事曆）

### 3.5 限制（要在設定頁說明）
- 自動同步在**開啟 App 時**執行。店家確認後，若客人一直沒開 App，事件會在下次開啟時才加入
- 推播內容本身會告知預約已確認，所以客人不會錯過資訊

### 3.6 手動加入
- 預約詳情頁的「加入行事曆」按鈕：未啟用自動同步的使用者也可以單筆加入
- 單筆加入的預約也記錄在對照表，之後取消時會一併刪除事件
- 顯示條件：已確認、尚未結束，且不在對照表中（或已被使用者手動刪除）；按下時沒有權限就先要求權限
