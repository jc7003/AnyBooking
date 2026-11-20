# 04 預約狀態機

## 1. 狀態圖

```
                 ┌──────────── 客人取消 ────────────┐
                 │                                  ▼
  (建立) ──► pending ──店家確認──► confirmed ──► cancelled
                 │  │                 │  ▲ │       ▲
          店家拒絕│  │逾時            │  │ └客人取消／店家取消（需原因）
                 ▼  ▼                 │  │
           rejected expired           │  └ 改期（狀態不變，只改時間；v1.1）
                                      │
                              結束時間到（系統）
                                      ▼
                                  completed ──店家標記（48h 內）──► no_show
                                      ▲
                  confirmed ──店家標記（開始後～結束後 48h）──► no_show
```

**有效狀態**（佔用時段）：`pending`、`confirmed`
**終止狀態**：`rejected`、`expired`、`cancelled`、`no_show`。`completed` 只能再轉為 `no_show`。

## 2. 轉換表

| # | 從 | 到 | 觸發者 | 條件 | 函式 |
|---|---|---|---|---|---|
| T1 | （無） | pending | 客人 | 通過 [01 §3.2](01-requirements.md) 全部條件 | `create_booking` |
| T2 | pending | confirmed | 店家 | `now() < expires_at` | `confirm_booking` |
| T3 | pending | rejected | 店家 | `now() < expires_at`；原因選填 | `reject_booking` |
| T4 | pending | expired | 系統 | `now() >= expires_at` | cron `expire_pending_bookings` |
| T5 | pending | cancelled | 客人 | `now() < starts_at` | `cancel_booking` |
| T6 | confirmed | cancelled | 客人 | `now() < starts_at` | `cancel_booking` |
| T7 | confirmed | cancelled | 店家 | `now() < starts_at`；**原因必填** | `cancel_booking` |
| T8 | confirmed | completed | 系統 | `now() >= ends_at` | cron `complete_finished_bookings` |
| T9 | confirmed / completed | no_show | 店家 | `starts_at <= now() < ends_at + 48h` | `mark_no_show` |
| T10 | pending / confirmed | cancelled | 店家（請假） | 請假期間與預約重疊；原因必填 | `create_time_off` |
| T11 | pending / confirmed（尚未開始） | cancelled → **刪除** | 系統 | 任一方刪除帳號 | `_delete_account`（經 Edge Function `delete-account`）：寫入 `cancelled` 事件讓 trigger 通知對方後，刪除這筆預約 |

任何不在表中的轉換，函式一律回傳 `INVALID_STATE`。

### 併發處理
- 所有轉換函式都用 `select ... for update` 鎖住該筆預約，再檢查狀態
- 店家按確認的同時 cron 把它設成逾時：誰先取得鎖誰贏，另一方看到狀態已改變，回傳 `INVALID_STATE`。App 端顯示「此預約已失效」並重新整理

## 3. 每個轉換的副作用

| 轉換 | 通知對象（推播 + 通知中心） | 對話系統訊息 | 行事曆（已啟用者） |
|---|---|---|---|
| T1 建立 | 店家：「新預約待確認」 | 「已送出 11/14（五）14:00 剪髮的預約」 | — |
| T2 確認 | 客人：「預約已確認」 | 「店家已確認預約」 | 客人、店家：新增事件 |
| T3 拒絕 | 客人：「預約未成立」＋原因 | 「店家無法接受此預約」（有原因時加「：原因」） | — |
| T4 逾時 | 客人：「店家未於期限內回應，時段已釋放」 | 「預約因逾時未確認已失效」 | — |
| T5 客人撤回 | 店家：「客人已取消預約」 | 「客人已取消預約」 | — |
| T6 客人取消 | 店家：「客人已取消預約」 | 「客人已取消預約」 | 雙方：刪除事件 |
| T7 店家取消 | 客人：「店家已取消預約」＋原因 | 「店家已取消預約：原因」 | 雙方：刪除事件 |
| T8 完成 | — | — | — |
| T9 未到場 | —（暫不通知客人） | — | — |
| T10 請假取消 | 客人：「店家臨時休息，預約已取消」＋訊息 | 店家填寫的訊息 | 雙方：刪除事件 |
| T11 帳號刪除 | 對方：「預約已取消（對方帳號已刪除）」，不帶導向路徑（預約已刪除） | 「對方帳號已刪除，預約已取消」（不連結預約） | 對方：刪除事件（預約消失，下次同步時刪除） |

### 其他事件（狀態不變）

| 事件 | 時機 | 通知對象 |
|---|---|---|
| `expiring_soon` | 待確認，距離 `expires_at` 剩 1 小時（期限本身 ≤ 1 小時則不發） | 店家 |
| `reminded_24h` | 已確認，開始前 24 小時（下單時已不足 24 小時則不發） | 客人 |
| `reminded_1h` | 已確認，開始前 1 小時 | 客人 |

## 4. 實作方式

1. RPC 函式改變 `bookings.status`，並寫入一筆 `booking_events`
2. `booking_events` 的 AFTER INSERT trigger 根據 `event` 決定：
   - 寫入 `notifications`（觸發推播）
   - 寫入 `messages`（`kind = 'system'`），並更新 `conversations.last_message_at`
3. 通知文案集中在一個 SQL 函式 `render_notification(event, booking)`，方便統一修改

行事曆同步**不由後端觸發**，而是 App 端依預約狀態同步（見 [07](07-notifications-calendar.md)）。
