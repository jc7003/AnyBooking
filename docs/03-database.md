# 03 資料庫結構

> 以下 SQL 是設計稿，實作時拆成多個 migration 檔。欄位命名一律 snake_case，時間一律 `timestamptz`。

## 1. 擴充套件與列舉

```sql
create extension if not exists btree_gist;   -- exclusion constraint 需要
create extension if not exists pg_cron;
create extension if not exists pg_net;

create type booking_status as enum (
  'pending',     -- 待確認
  'confirmed',   -- 已確認
  'rejected',    -- 已拒絕（店家）
  'expired',     -- 已失效（逾時未確認）
  'cancelled',   -- 已取消
  'completed',   -- 已完成
  'no_show'      -- 未到場
);

create type actor_type as enum ('customer', 'merchant', 'system');

create type lead_time_mode as enum (
  'minutes_before',      -- 開始前 N 分鐘
  'previous_day_at'      -- 前一天 HH:mm 前
);

create type message_kind as enum ('text', 'system');
```

## 2. 使用者與店家

```sql
create table profiles (
  id           uuid primary key,          -- = auth.users.id。刻意不加 FK cascade：
                                          -- 刪除帳號時 auth 使用者會被刪除，但匿名化的
                                          -- profile 要保留，歷史預約與對話才不會斷掉
  display_name text not null,             -- 註冊時帶入 Google/Apple 名稱，沒有則為 ''；
                                          -- 為 '' 表示尚未完成 S03 建立個人資料
  avatar_path  text,                      -- Storage 路徑
  phone        text,
  created_at   timestamptz not null default now(),
  deleted_at   timestamptz                -- 刪除帳號時做匿名化
);

create table shops (
  id           uuid primary key default gen_random_uuid(),
  owner_id     uuid not null unique references profiles(id),  -- MVP：一人一店
  name         text not null,
  description  text,
  address      text,
  phone        text,
  cover_path   text,
  share_code   text not null unique,      -- 8 碼英數，分享網址用
  timezone     text not null default 'Asia/Taipei',
  is_published boolean not null default false,  -- 設定完成才公開
  created_at   timestamptz not null default now()
);

create table shop_settings (
  shop_id                 uuid primary key references shops(id) on delete cascade,
  booking_window_months   int  not null default 3  check (booking_window_months between 1 and 6),
  buffer_minutes          int  not null default 10 check (buffer_minutes in (0,5,10,15,20,30)),
  lead_time_mode          lead_time_mode not null default 'minutes_before',
  lead_time_minutes       int  not null default 120
                          check (lead_time_minutes in (0,30,60,120,180,360,720,1440)),
  lead_time_prev_day_at   time not null default '21:00',
  confirm_timeout_hours   int  not null default 12 check (confirm_timeout_hours in (1,3,6,12,24,48)),
  daily_limit_per_customer int default 1 check (daily_limit_per_customer between 1 and 10), -- null = 不限制；預設 1（docs/01 §2.3）
  updated_at              timestamptz not null default now()
);
-- 建立 shop 時以 trigger 自動建立一筆預設 shop_settings
```

## 3. 服務、營業時間、請假

```sql
create table services (
  id               uuid primary key default gen_random_uuid(),
  shop_id          uuid not null references shops(id) on delete cascade,
  name             text not null,
  description      text,
  duration_minutes int  not null check (duration_minutes > 0
                                        and duration_minutes <= 480
                                        and duration_minutes % 30 = 0),
  price            int  check (price >= 0),          -- 新台幣，null = 不顯示
  is_active        boolean not null default true,
  sort_order       int not null default 0,
  created_at       timestamptz not null default now()
);

create table business_hours (
  id         uuid primary key default gen_random_uuid(),
  shop_id    uuid not null references shops(id) on delete cascade,
  weekday    int  not null check (weekday between 1 and 7),   -- ISO：1=週一 … 7=週日
  open_time  time not null,
  close_time time not null,
  check (close_time > open_time),
  check (extract(minute from open_time)  in (0,30) and extract(second from open_time)  = 0),
  check (extract(minute from close_time) in (0,30) and extract(second from close_time) = 0)
);
-- 同一店家、同一天的時段不可重疊
alter table business_hours add constraint business_hours_no_overlap
  exclude using gist (
    shop_id with =,
    weekday with =,
    tsrange('2000-01-01'::date + open_time, '2000-01-01'::date + close_time) with &&
  );

create table time_off (
  id         uuid primary key default gen_random_uuid(),
  shop_id    uuid not null references shops(id) on delete cascade,
  starts_at  timestamptz not null,
  ends_at    timestamptz not null,
  reason     text,                        -- 只給店家自己看
  created_at timestamptz not null default now(),
  check (ends_at > starts_at)
);
create index on time_off (shop_id, starts_at, ends_at);
```

## 4. 預約

```sql
create table bookings (
  id               uuid primary key default gen_random_uuid(),
  shop_id          uuid not null references shops(id),
  customer_id      uuid not null references profiles(id),
  service_id       uuid references services(id) on delete set null,

  -- 快照：建立當下的值，之後店家修改設定也不影響
  service_name     text not null,
  duration_minutes int  not null,
  price            int,
  buffer_minutes   int  not null,

  starts_at        timestamptz not null,
  ends_at          timestamptz not null,   -- starts_at + duration
  blocked_until    timestamptz not null,   -- ceil30(ends_at + buffer)，佔用範圍的結尾

  status           booking_status not null default 'pending',
  expires_at       timestamptz,            -- 待確認的期限，確認後保留原值
  customer_note    text check (char_length(customer_note) <= 200),

  cancelled_by     actor_type,
  cancel_reason    text,
  confirmed_at     timestamptz,
  closed_at        timestamptz,            -- 進入終止狀態的時間

  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),

  check (ends_at > starts_at),
  check (blocked_until >= ends_at),
  check (extract(minute from starts_at at time zone 'UTC') in (0,30)
         and extract(second from starts_at at time zone 'UTC') = 0)
);

-- ★ 防止重複預約的最後防線：同店家「有效」預約的佔用範圍不可重疊
alter table bookings add constraint bookings_no_overlap
  exclude using gist (
    shop_id with =,
    tstzrange(starts_at, blocked_until, '[)') with &&
  ) where (status in ('pending', 'confirmed'));

create index on bookings (shop_id, starts_at);
create index on bookings (customer_id, starts_at);
create index on bookings (status, expires_at) where status = 'pending';
create index on bookings (status, ends_at)    where status = 'confirmed';
```

> 註：`starts_at` 對齊 :00/:30 的 check 以 UTC 判斷，對整點時差的時區（如 +08:00）成立。若未來支援 +05:30 這類時區需要調整。

### 4.1 預約事件紀錄

每次狀態變化寫一筆，作為通知、系統訊息、稽核的來源。

```sql
create table booking_events (
  id          bigint generated always as identity primary key,
  booking_id  uuid not null references bookings(id) on delete cascade,
  event       text not null,   -- created / confirmed / rejected / expired / cancelled / completed / no_show / reminded_24h / reminded_1h / expiring_soon
  actor       actor_type not null,
  actor_id    uuid,            -- system 時為 null
  from_status booking_status,
  to_status   booking_status,
  payload     jsonb not null default '{}',   -- 例如取消原因
  created_at  timestamptz not null default now()
);
create unique index booking_events_reminder_once
  on booking_events (booking_id, event)
  where event in ('reminded_24h', 'reminded_1h', 'expiring_soon');   -- 提醒只發一次
```

## 5. 對話

```sql
create table conversations (
  id                     uuid primary key default gen_random_uuid(),
  shop_id                uuid not null references shops(id),
  customer_id            uuid not null references profiles(id),
  last_message_at        timestamptz,
  last_message_preview   text,
  customer_last_read_at  timestamptz,
  merchant_last_read_at  timestamptz,
  party_deleted_at       timestamptz,   -- 客人或店家擁有者刪除帳號的時間；設定後不能再傳訊息（06 §7）
  customer_hidden_at     timestamptz,   -- 客人「移除對話」的時間；之後有新訊息時重新顯示（08 §1.8）
  merchant_hidden_at     timestamptz,   -- 店家「移除對話」的時間；同上
  created_at             timestamptz not null default now(),
  unique (shop_id, customer_id)
);

create table messages (
  id               bigint generated always as identity primary key,
  conversation_id  uuid not null references conversations(id) on delete cascade,
  sender_id        uuid references profiles(id),          -- system 訊息為 null
  kind             message_kind not null default 'text',
  body             text not null check (char_length(body) between 1 and 1000),
  booking_id       uuid references bookings(id),          -- 系統訊息連結到的預約
  created_at       timestamptz not null default now(),
  check ((kind = 'system') = (sender_id is null))
);
create index on messages (conversation_id, created_at desc);

create table shop_blocks (           -- 店家封鎖客人
  shop_id     uuid not null references shops(id) on delete cascade,
  customer_id uuid not null references profiles(id),
  created_at  timestamptz not null default now(),
  primary key (shop_id, customer_id)
);

create table reports (               -- 檢舉
  id          uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references profiles(id),
  target_type text not null check (target_type in ('user','shop','message')),
  target_id   text not null,
  reason      text not null,
  created_at  timestamptz not null default now()
);
```

## 6. 通知與裝置

```sql
create table devices (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references profiles(id) on delete cascade,
  fcm_token   text not null unique,
  platform    text not null check (platform in ('ios','android')),
  updated_at  timestamptz not null default now()
);

create table notifications (
  id          bigint generated always as identity primary key,
  user_id     uuid not null references profiles(id) on delete cascade,
  type        text not null,            -- 見 07 文件的通知類型表
  title       text not null,
  body        text not null,
  data        jsonb not null default '{}',   -- { "route": "/bookings/<id>", "booking_id": ... }
  read_at     timestamptz,
  push_sent_at timestamptz,
  created_at  timestamptz not null default now()
);
create index on notifications (user_id, created_at desc);
```

## 7. RLS 規則

所有表 `alter table ... enable row level security;`。下表中「—」代表沒有 policy，等於拒絕。

| 表 | SELECT | INSERT | UPDATE | DELETE |
|---|---|---|---|---|
| profiles | 自己；或與自己有預約／對話關係的人（只開放 display_name、avatar） | 由 auth trigger 建立 | 自己 | — |
| shops | `is_published` 的店，或擁有者 | 自己（owner_id = auth.uid()） | 擁有者 | — |
| shop_settings | 所有人（客人端需要顯示規則） | 由 trigger 建立 | 擁有者 | — |
| services | 已公開店的 `is_active` 服務；擁有者看全部 | 擁有者 | 擁有者 | 擁有者 |
| business_hours | 所有人 | 擁有者 | 擁有者 | 擁有者 |
| time_off | 擁有者 | — **（僅 RPC）** | — | 擁有者可刪除未來的請假 |
| bookings | 客人本人或該店擁有者 | — **（僅 RPC）** | — **（僅 RPC）** | — |
| booking_events | 同 bookings | — | — | — |
| conversations | 客人本人或該店擁有者 | — **（由 trigger 建立）** | — **（已讀用 RPC）** | — |
| messages | 對話參與者 | — **（僅 RPC `send_message`，見 [08 §1.2](08-chat-and-time-off.md)）** | — | — |
| shop_blocks | 擁有者 | 擁有者 | — | 擁有者 |
| reports | — | 自己 | — | — |
| devices | 自己 | 自己 | 自己 | 自己 |
| notifications | 自己 | — | 自己（只允許更新 read_at，用 RPC 較安全） | — |

> **profiles 的部分欄位開放**：以 view `public_profiles(id, display_name, avatar_path)` 處理，不要直接開放整張表，避免手機號碼外洩。

### 7.1 客人看不到別人的預約，但時段計算需要知道哪些時段被佔用
`get_available_slots` 是 `security definer` 函式，在函式內讀取所有預約，但**只回傳時段，不回傳任何預約資料**。

### 7.2 Storage（照片）

資料表只存 Storage 路徑（`shops.cover_path`、`profiles.avatar_path`），圖片放在 Supabase Storage。

| bucket | 公開 | 路徑 | 寫入（insert／update／delete） |
|---|---|---|---|
| `shop-covers` | 是 | `<shop_id>/<時間戳>.<副檔名>` | 該店家的 `owner_id = auth.uid()` |
| `avatars` | 是 | `<user_id>/<時間戳>.<副檔名>` | 第一層資料夾 = `auth.uid()` |

- **公開 bucket**：讀取不需權限，App 與網站以公開網址直接顯示。路徑含 uuid，無法猜測；但取得網址的人都能看到圖片（大頭貼也是）
- 每次更換照片用新檔名（避免快取到舊圖），更新欄位後刪除舊檔
- 限制：單檔 5 MB，只允許 `image/jpeg`、`image/png`、`image/webp`（設定在 bucket）；App 上傳前縮到最長邊 1600px
- 刪除帳號匿名化時（[06](06-backend-functions.md)），一併刪除該使用者的大頭貼檔案
- Storage policy 也要有 pgTAP 測試：他人不能寫入別人的資料夾

## 8. 時間工具函式

```sql
-- 向上取整到 30 分鐘
create function ceil_to_30min(ts timestamptz) returns timestamptz
language sql immutable as $$
  select date_bin('30 minutes', ts - interval '1 microsecond', timestamptz '2000-01-01 00:00:00+00')
         + interval '30 minutes'
$$;
-- 例：10:40 → 11:00；11:00 → 11:00；11:00:00.000001 → 11:30
```

## 9. Migration 拆分建議

1. `extensions_and_enums`
2. `profiles_and_auth_trigger`
3. `shops_and_settings`
4. `services_hours_time_off`
5. `bookings_and_events`
6. `conversations_messages`
7. `devices_notifications`
8. `rls_policies`
9. `fn_time_utils`
10. `fn_get_available_slots`
11. `fn_booking_actions`
12. `fn_time_off`
13. `triggers_notifications_messages`
14. `cron_jobs`
