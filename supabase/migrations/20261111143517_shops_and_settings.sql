-- M2.3 shops、shop_settings（docs/03-database.md §2）

-- 通用：更新時自動寫入 updated_at
create function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create table public.shops (
  id           uuid primary key default gen_random_uuid(),
  owner_id     uuid not null unique references public.profiles(id),  -- MVP：一人一店
  name         text not null,
  description  text,
  address      text,
  phone        text,
  cover_path   text,
  share_code   text not null unique,      -- 8 碼英數，分享網址用（由 trigger 產生）
  timezone     text not null default 'Asia/Taipei',
  is_published boolean not null default false,  -- 設定完成才公開
  created_at   timestamptz not null default now()
);

create table public.shop_settings (
  shop_id                  uuid primary key references public.shops(id) on delete cascade,
  booking_window_months    int  not null default 3  check (booking_window_months between 1 and 6),
  buffer_minutes           int  not null default 10 check (buffer_minutes in (0,5,10,15,20,30)),
  lead_time_mode           public.lead_time_mode not null default 'minutes_before',
  lead_time_minutes        int  not null default 120
                           check (lead_time_minutes in (0,30,60,120,180,360,720,1440)),
  lead_time_prev_day_at    time not null default '21:00',
  confirm_timeout_hours    int  not null default 12 check (confirm_timeout_hours in (1,3,6,12,24,48)),
  daily_limit_per_customer int  check (daily_limit_per_customer between 1 and 10), -- null = 不限制
  updated_at               timestamptz not null default now()
);

create trigger shop_settings_set_updated_at
  before update on public.shop_settings
  for each row execute function public.set_updated_at();

-- ── share_code：8 碼小寫英數，一律由系統產生 ─────────────────
create function public.generate_share_code()
returns text
language plpgsql
volatile
set search_path = ''
as $$
declare
  alphabet constant text := 'abcdefghijklmnopqrstuvwxyz0123456789';
  bytes bytea := extensions.gen_random_bytes(8);
  code text := '';
begin
  for i in 0..7 loop
    code := code || substr(alphabet, (get_byte(bytes, i) % 36) + 1, 1);
  end loop;
  return code;
end;
$$;

create function public.shops_before_insert()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  candidate text;
begin
  -- 不採用呼叫端提供的值；碰撞機率極低，仍重試以防萬一
  loop
    candidate := public.generate_share_code();
    exit when not exists (select 1 from public.shops where share_code = candidate);
  end loop;
  new.share_code := candidate;
  return new;
end;
$$;

create trigger shops_before_insert
  before insert on public.shops
  for each row execute function public.shops_before_insert();

-- 建立店家時自動產生預設設定
create function public.shops_after_insert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.shop_settings (shop_id) values (new.id);
  return new;
end;
$$;

create trigger shops_after_insert
  after insert on public.shops
  for each row execute function public.shops_after_insert();

revoke execute on function public.shops_after_insert() from public, anon, authenticated;

-- ── RLS：shops（docs/03 §7）──────────────────────────────────
alter table public.shops enable row level security;

create policy "shops: read published or own"
  on public.shops for select
  to anon, authenticated
  using (is_published or owner_id = (select auth.uid()));

create policy "shops: create own"
  on public.shops for insert
  to authenticated
  with check (owner_id = (select auth.uid()));

create policy "shops: owner updates"
  on public.shops for update
  to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

revoke all on public.shops from anon, authenticated;
grant select on public.shops to anon, authenticated;
grant insert (owner_id, name, description, address, phone, cover_path, timezone, is_published)
  on public.shops to authenticated;
grant update (name, description, address, phone, cover_path, timezone, is_published)
  on public.shops to authenticated;

-- ── RLS：shop_settings ───────────────────────────────────────
alter table public.shop_settings enable row level security;

-- 客人端需要顯示規則
create policy "shop_settings: read all"
  on public.shop_settings for select
  to anon, authenticated
  using (true);

create policy "shop_settings: owner updates"
  on public.shop_settings for update
  to authenticated
  using (exists (select 1 from public.shops s
                 where s.id = shop_id and s.owner_id = (select auth.uid())))
  with check (exists (select 1 from public.shops s
                      where s.id = shop_id and s.owner_id = (select auth.uid())));

revoke all on public.shop_settings from anon, authenticated;
grant select on public.shop_settings to anon, authenticated;
grant update (booking_window_months, buffer_minutes, lead_time_mode, lead_time_minutes,
              lead_time_prev_day_at, confirm_timeout_hours, daily_limit_per_customer)
  on public.shop_settings to authenticated;
