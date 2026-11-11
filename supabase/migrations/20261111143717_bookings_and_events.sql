-- M2.5 bookings、booking_events（docs/03-database.md §4）
-- 寫入一律經由 RPC（M4.4、M4.5），App 只能讀

create table public.bookings (
  id               uuid primary key default gen_random_uuid(),
  shop_id          uuid not null references public.shops(id),
  customer_id      uuid not null references public.profiles(id),
  service_id       uuid references public.services(id) on delete set null,

  -- 快照：建立當下的值，之後店家修改設定也不影響
  service_name     text not null,
  duration_minutes int  not null,
  price            int,
  buffer_minutes   int  not null,

  starts_at        timestamptz not null,
  ends_at          timestamptz not null,   -- starts_at + duration
  blocked_until    timestamptz not null,   -- ceil30(ends_at + buffer)，佔用範圍的結尾

  status           public.booking_status not null default 'pending',
  expires_at       timestamptz,            -- 待確認的期限，確認後保留原值
  customer_note    text check (char_length(customer_note) <= 200),

  cancelled_by     public.actor_type,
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
alter table public.bookings add constraint bookings_no_overlap
  exclude using gist (
    shop_id with =,
    tstzrange(starts_at, blocked_until, '[)') with &&
  ) where (status in ('pending', 'confirmed'));

create index on public.bookings (shop_id, starts_at);
create index on public.bookings (customer_id, starts_at);
create index on public.bookings (status, expires_at) where status = 'pending';
create index on public.bookings (status, ends_at)    where status = 'confirmed';

create trigger bookings_set_updated_at
  before update on public.bookings
  for each row execute function public.set_updated_at();

-- 預約事件紀錄：每次狀態變化一筆，作為通知、系統訊息、稽核的來源
create table public.booking_events (
  id          bigint generated always as identity primary key,
  booking_id  uuid not null references public.bookings(id) on delete cascade,
  event       text not null,   -- created / confirmed / rejected / expired / cancelled / completed / no_show / reminded_24h / reminded_1h / expiring_soon
  actor       public.actor_type not null,
  actor_id    uuid,            -- system 時為 null
  from_status public.booking_status,
  to_status   public.booking_status,
  payload     jsonb not null default '{}',   -- 例如取消原因
  created_at  timestamptz not null default now()
);
create index on public.booking_events (booking_id, created_at);
create unique index booking_events_reminder_once
  on public.booking_events (booking_id, event)
  where event in ('reminded_24h', 'reminded_1h', 'expiring_soon');   -- 提醒只發一次

-- ── RLS（docs/03 §7）：客人本人或該店擁有者可讀，沒有寫入 policy ──
alter table public.bookings enable row level security;

create policy "bookings: customer or shop owner reads"
  on public.bookings for select
  to authenticated
  using (customer_id = (select auth.uid()) or public.is_shop_owner(shop_id));

revoke all on public.bookings from anon, authenticated;
grant select on public.bookings to authenticated;

alter table public.booking_events enable row level security;

create policy "booking_events: same as bookings"
  on public.booking_events for select
  to authenticated
  using (exists (
    select 1 from public.bookings b
    where b.id = booking_id
      and (b.customer_id = (select auth.uid()) or public.is_shop_owner(b.shop_id))
  ));

revoke all on public.booking_events from anon, authenticated;
grant select on public.booking_events to authenticated;
