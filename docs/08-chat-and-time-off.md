# 08 對話與請假

## 1. 對話

### 1.1 結構
- **一位客人 ↔ 一家店 = 一個對話串**（`conversations` 的 `unique(shop_id, customer_id)`）
- 客人第一次向該店建立預約時，由 `create_booking` 自動建立對話
- 沒有預約紀錄的客人**不能**主動發起對話，避免騷擾
- 預約狀態變化會以系統訊息插入對話（文案見 [04 §3](04-booking-state-machine.md)）

### 1.2 訊息
- MVP 只支援文字，1～1000 字
- 系統訊息可以帶 `booking_id`，App 顯示為卡片，點擊進入預約詳情
- 發送一律透過 `send_message` RPC

### 1.3 即時更新
- 聊天室畫面：Realtime 訂閱 `messages`（`conversation_id = 目前對話`）
- 對話列表：Realtime 訂閱 `conversations`（自己參與的），依 `last_message_at` 排序
- 進入聊天室、收到新訊息且畫面在前景時 → `mark_conversation_read`

### 1.4 未讀數
```
客人未讀 = last_message_at > customer_last_read_at（或 customer_last_read_at 為 null）
店家未讀 = last_message_at > merchant_last_read_at
```
- 列表只顯示「有未讀」的圓點；底部導覽列顯示未讀對話數
- 精確的未讀訊息數不是 MVP 需求

### 1.5 推播
- 對方收到 `new_message` 通知
- 若對方**正在該聊天室**（App 前景），App 端不顯示橫幅

### 1.6 封鎖與檢舉
- 店家在對話或客人資料頁可以「封鎖此客人」
  - 被封鎖的客人：無法預約此店（`BLOCKED`）、無法發送訊息
  - 既有的未來預約**不會**自動取消，店家需自行處理
  - 被封鎖者看到的是「目前無法預約此店家」，不會顯示「你被封鎖了」
- 雙方都可以檢舉對方或單則訊息 → 寫入 `reports`，初期由你在 Supabase Dashboard 人工處理

### 1.6.1 對方刪除帳號
- 對話保留，`conversations.party_deleted_at` 記錄刪除時間，並有系統訊息「對方已刪除帳號，無法再傳送訊息」
- 聊天室最上方顯示提示「對方已刪除帳號」，輸入框改為停用（伺服器端 `send_message` 也會拒絕）
- 對方名稱顯示「已刪除的使用者」；客人看到的店名不變（店家已停止公開）

### 1.7 聊天室畫面
```
┌──────────────────────────────┐
│ ←  阿哲理髮                 ⋮ │  ⋮：店家資訊／封鎖／檢舉
├──────────────────────────────┤
│   ┌ 系統 ──────────────────┐ │
│   │ 已送出 11/14（五）14:00 │ │
│   │ 剪髮的預約   [查看預約]  │ │
│   └────────────────────────┘ │
│                ┌───────────┐ │
│                │ 請問可以…  │ │  自己的訊息靠右
│                └───────────┘ │
│ ┌───────────┐                │
│ │ 可以喔！   │                │  對方的訊息靠左
│ └───────────┘                │
├──────────────────────────────┤
│ [輸入訊息…            ] [送出] │
└──────────────────────────────┘
```

## 2. 請假流程

### 2.1 流程

```
店家：設定 → 請假 → 新增請假
  │
  ├ 選擇開始與結束（日期 + 時間，預設整天）
  ├ 原因（選填，只有自己看得到）
  │
  ▼
App 呼叫 preview_time_off
  │
  ├─ 沒有受影響的預約 → 確認 → create_time_off → 完成
  │
  └─ 有 N 筆受影響的預約
       │
       ▼
     顯示「以下 N 筆預約將被取消」列表（客人、時間、服務、狀態）
     ＋ 必填：「給客人的訊息」
       預設文案：「很抱歉，店家當天臨時休息，您的預約已取消。歡迎重新預約其他時段，有任何問題可以直接傳訊息給我。」
       │
       ▼
     [取消這些預約並請假] → create_time_off（同一交易內取消全部並建立請假）
       │
       ▼
     每位客人收到：推播 booking_cancelled_time_off ＋ 對話中的系統訊息（含店家的訊息）
     完成畫面：「已通知 N 位客人」，並列出每位客人的 [傳訊息] 按鈕，方便個別聯繫
```

### 2.2 設計說明
- **為什麼一次全部取消？** 確保客人一定會收到通知，店家不會漏掉任何一筆
- **個別溝通**：完成畫面直接提供每位客人的對話入口，店家可以個別協調改期
- **為什麼不先保留預約再提議改期？** 會讓請假卡在「等客人回覆」的中間狀態，流程複雜很多。改期功能放在 v1.1（見 §3）

### 2.3 請假列表
- 設定 → 請假：列出未來的請假，可以刪除
- 刪除請假後時段自動恢復，**被取消的預約不會恢復**（列表上要提示這一點）

## 3. 改期（v1.1，MVP 不做）

```sql
create table reschedule_requests (
  id                 uuid primary key default gen_random_uuid(),
  booking_id         uuid not null references bookings(id),
  proposed_by        actor_type not null,
  proposed_starts_at timestamptz not null,
  status             text not null default 'pending'  -- pending / accepted / declined / expired
                     check (status in ('pending','accepted','declined','expired')),
  expires_at         timestamptz not null,
  created_at         timestamptz not null default now()
);
```

- 一方提議新時間，另一方接受後，在同一交易內更新原預約的 `starts_at`、`ends_at`、`blocked_until`（狀態維持 `confirmed`，預約 ID 不變，行事曆事件會被更新而不是重建）
- 提議的時段**不保留**，接受時再驗證一次；若已被約走，回傳 `SLOT_UNAVAILABLE`
- 每筆預約同時只能有一個 pending 的提議
