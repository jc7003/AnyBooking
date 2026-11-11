-- M2.6 conversations、messages、shop_blocks、reports（docs/03-database.md §5、docs/08 §1）

-- 一位客人 ↔ 一家店 = 一個對話串；由 create_booking／get_or_create_conversation 建立
create table public.conversations (
  id                     uuid primary key default gen_random_uuid(),
  shop_id                uuid not null references public.shops(id),
  customer_id            uuid not null references public.profiles(id),
  last_message_at        timestamptz,
  last_message_preview   text,
  customer_last_read_at  timestamptz,
  merchant_last_read_at  timestamptz,
  created_at             timestamptz not null default now(),
  unique (shop_id, customer_id)
);
create index on public.conversations (customer_id, last_message_at desc);

create table public.messages (
  id               bigint generated always as identity primary key,
  conversation_id  uuid not null references public.conversations(id) on delete cascade,
  sender_id        uuid references public.profiles(id),          -- system 訊息為 null
  kind             public.message_kind not null default 'text',
  body             text not null check (char_length(body) between 1 and 1000),
  booking_id       uuid references public.bookings(id),          -- 系統訊息連結到的預約
  created_at       timestamptz not null default now(),
  check ((kind = 'system') = (sender_id is null))
);
create index on public.messages (conversation_id, created_at desc);

create table public.shop_blocks (           -- 店家封鎖客人
  shop_id     uuid not null references public.shops(id) on delete cascade,
  customer_id uuid not null references public.profiles(id),
  created_at  timestamptz not null default now(),
  primary key (shop_id, customer_id)
);

create table public.reports (               -- 檢舉，初期在 Dashboard 人工處理
  id          uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.profiles(id),
  target_type text not null check (target_type in ('user','shop','message')),
  target_id   text not null,
  reason      text not null,
  created_at  timestamptz not null default now()
);

-- ── RLS（docs/03 §7）─────────────────────────────────────────
alter table public.conversations enable row level security;
create policy "conversations: participants read"
  on public.conversations for select
  to authenticated
  using (customer_id = (select auth.uid()) or public.is_shop_owner(shop_id));
-- 建立、已讀一律走 RPC／trigger
revoke all on public.conversations from anon, authenticated;
grant select on public.conversations to authenticated;

alter table public.messages enable row level security;
create policy "messages: participants read"
  on public.messages for select
  to authenticated
  using (exists (
    select 1 from public.conversations c
    where c.id = conversation_id
      and (c.customer_id = (select auth.uid()) or public.is_shop_owner(c.shop_id))
  ));
-- 發送一律走 RPC send_message
revoke all on public.messages from anon, authenticated;
grant select on public.messages to authenticated;

alter table public.shop_blocks enable row level security;
create policy "shop_blocks: owner reads" on public.shop_blocks for select
  to authenticated using (public.is_shop_owner(shop_id));
create policy "shop_blocks: owner blocks" on public.shop_blocks for insert
  to authenticated with check (public.is_shop_owner(shop_id));
create policy "shop_blocks: owner unblocks" on public.shop_blocks for delete
  to authenticated using (public.is_shop_owner(shop_id));
revoke all on public.shop_blocks from anon, authenticated;
grant select, delete on public.shop_blocks to authenticated;
grant insert (shop_id, customer_id) on public.shop_blocks to authenticated;

alter table public.reports enable row level security;
create policy "reports: file own" on public.reports for insert
  to authenticated with check (reporter_id = (select auth.uid()));
revoke all on public.reports from anon, authenticated;
grant insert (reporter_id, target_type, target_id, reason) on public.reports to authenticated;
