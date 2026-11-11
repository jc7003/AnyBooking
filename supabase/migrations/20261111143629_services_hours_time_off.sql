-- M2.4 services、business_hours、time_off（docs/03-database.md §3）

create table public.services (
  id               uuid primary key default gen_random_uuid(),
  shop_id          uuid not null references public.shops(id) on delete cascade,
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
create index on public.services (shop_id, sort_order);

create table public.business_hours (
  id         uuid primary key default gen_random_uuid(),
  shop_id    uuid not null references public.shops(id) on delete cascade,
  weekday    int  not null check (weekday between 1 and 7),   -- ISO：1=週一 … 7=週日
  open_time  time not null,
  close_time time not null,
  check (close_time > open_time),
  check (extract(minute from open_time)  in (0,30) and extract(second from open_time)  = 0),
  check (extract(minute from close_time) in (0,30) and extract(second from close_time) = 0)
);
-- 同一店家、同一天的時段不可重疊（相接可以，例如 09:00–12:00 與 12:00–18:00）
alter table public.business_hours add constraint business_hours_no_overlap
  exclude using gist (
    shop_id with =,
    weekday with =,
    tsrange('2000-01-01'::date + open_time, '2000-01-01'::date + close_time) with &&
  );

create table public.time_off (
  id         uuid primary key default gen_random_uuid(),
  shop_id    uuid not null references public.shops(id) on delete cascade,
  starts_at  timestamptz not null,
  ends_at    timestamptz not null,
  reason     text,                        -- 只給店家自己看
  created_at timestamptz not null default now(),
  check (ends_at > starts_at)
);
create index on public.time_off (shop_id, starts_at, ends_at);

-- ── 共用：是否為該店擁有者 ───────────────────────────────────
-- security definer：不受 shops 的 RLS 影響，避免 policy 互相查詢
create function public.is_shop_owner(p_shop_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.shops
    where id = p_shop_id and owner_id = (select auth.uid())
  );
$$;

-- ── RLS：services（docs/03 §7）───────────────────────────────
alter table public.services enable row level security;

create policy "services: read active of published shops, owner reads all"
  on public.services for select
  to anon, authenticated
  using (
    (is_active and exists (select 1 from public.shops s where s.id = shop_id and s.is_published))
    or public.is_shop_owner(shop_id)
  );
create policy "services: owner inserts" on public.services for insert
  to authenticated with check (public.is_shop_owner(shop_id));
create policy "services: owner updates" on public.services for update
  to authenticated using (public.is_shop_owner(shop_id)) with check (public.is_shop_owner(shop_id));
create policy "services: owner deletes" on public.services for delete
  to authenticated using (public.is_shop_owner(shop_id));

revoke all on public.services from anon, authenticated;
grant select on public.services to anon, authenticated;
grant insert (shop_id, name, description, duration_minutes, price, is_active, sort_order)
  on public.services to authenticated;
grant update (name, description, duration_minutes, price, is_active, sort_order)
  on public.services to authenticated;
grant delete on public.services to authenticated;

-- ── RLS：business_hours ──────────────────────────────────────
alter table public.business_hours enable row level security;

create policy "business_hours: read all" on public.business_hours for select
  to anon, authenticated using (true);
create policy "business_hours: owner inserts" on public.business_hours for insert
  to authenticated with check (public.is_shop_owner(shop_id));
create policy "business_hours: owner updates" on public.business_hours for update
  to authenticated using (public.is_shop_owner(shop_id)) with check (public.is_shop_owner(shop_id));
create policy "business_hours: owner deletes" on public.business_hours for delete
  to authenticated using (public.is_shop_owner(shop_id));

revoke all on public.business_hours from anon, authenticated;
grant select on public.business_hours to anon, authenticated;
grant insert (shop_id, weekday, open_time, close_time) on public.business_hours to authenticated;
grant update (weekday, open_time, close_time) on public.business_hours to authenticated;
grant delete on public.business_hours to authenticated;

-- ── RLS：time_off ────────────────────────────────────────────
-- 新增只能透過 RPC create_time_off（M7.5，會一併取消受影響的預約）
alter table public.time_off enable row level security;

create policy "time_off: owner reads" on public.time_off for select
  to authenticated using (public.is_shop_owner(shop_id));
create policy "time_off: owner deletes future" on public.time_off for delete
  to authenticated using (public.is_shop_owner(shop_id) and starts_at > now());

revoke all on public.time_off from anon, authenticated;
grant select, delete on public.time_off to authenticated;
