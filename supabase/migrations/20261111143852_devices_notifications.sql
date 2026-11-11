-- M2.7 devices、notifications（docs/03-database.md §6）

create table public.devices (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references public.profiles(id) on delete cascade,
  fcm_token   text not null unique,
  platform    text not null check (platform in ('ios','android')),
  updated_at  timestamptz not null default now()
);
create index on public.devices (user_id);

create trigger devices_set_updated_at
  before update on public.devices
  for each row execute function public.set_updated_at();

-- 由 trigger（booking_events → notifications）寫入，App 只能讀與標記已讀
create table public.notifications (
  id           bigint generated always as identity primary key,
  user_id      uuid not null references public.profiles(id) on delete cascade,
  type         text not null,                 -- 見 docs/07 的通知類型表
  title        text not null,
  body         text not null,
  data         jsonb not null default '{}',   -- { "route": "/bookings/<id>", "booking_id": ... }
  read_at      timestamptz,
  push_sent_at timestamptz,
  created_at   timestamptz not null default now()
);
create index on public.notifications (user_id, created_at desc);

-- ── RLS（docs/03 §7）─────────────────────────────────────────
alter table public.devices enable row level security;
create policy "devices: own read" on public.devices for select
  to authenticated using (user_id = (select auth.uid()));
create policy "devices: own insert" on public.devices for insert
  to authenticated with check (user_id = (select auth.uid()));
create policy "devices: own update" on public.devices for update
  to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "devices: own delete" on public.devices for delete
  to authenticated using (user_id = (select auth.uid()));
revoke all on public.devices from anon, authenticated;
grant select, delete on public.devices to authenticated;
grant insert (user_id, fcm_token, platform) on public.devices to authenticated;
grant update (fcm_token, platform) on public.devices to authenticated;

alter table public.notifications enable row level security;
create policy "notifications: own read" on public.notifications for select
  to authenticated using (user_id = (select auth.uid()));
create policy "notifications: own mark read" on public.notifications for update
  to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
revoke all on public.notifications from anon, authenticated;
grant select on public.notifications to authenticated;
grant update (read_at) on public.notifications to authenticated;   -- 只能改已讀時間
