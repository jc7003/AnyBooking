-- M5.2 排程函式（docs/06 §9）：以固定的 p_now 測試
begin;
create extension if not exists pgtap with schema extensions;
truncate public.profiles cascade;
select plan(34);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'owner@test.dev'),
  ('00000000-0000-0000-0000-0000000000c1', 'x@test.dev');
insert into public.shops (id, owner_id, name, is_published) values
  ('00000000-0000-0000-0000-00000000aa01', '00000000-0000-0000-0000-0000000000a1', 'A 店', true);
insert into public.services (id, shop_id, name, duration_minutes) values
  ('00000000-0000-0000-0000-0000000005c1', '00000000-0000-0000-0000-00000000aa01', '剪髮', 30);

-- 建立一筆 30 分鐘的預約，回傳 id
create function pg_temp.mk(
  p_status public.booking_status, p_starts timestamptz,
  p_created timestamptz default '2026-11-01 00:00+08',
  p_expires timestamptz default null
) returns uuid language sql as $$
  insert into public.bookings (shop_id, customer_id, service_id, service_name, duration_minutes, buffer_minutes,
                               starts_at, ends_at, blocked_until, status, expires_at, created_at)
  values ('00000000-0000-0000-0000-00000000aa01', '00000000-0000-0000-0000-0000000000c1',
          '00000000-0000-0000-0000-0000000005c1', '剪髮', 30, 0,
          p_starts, p_starts + interval '30 minutes', p_starts + interval '30 minutes',
          p_status, coalesce(p_expires, p_starts), p_created)
  returning id
$$;
create function pg_temp.status(p_id uuid) returns text language sql as $$
  select status::text from public.bookings where id = p_id
$$;
create function pg_temp.events(p_id uuid) returns text language sql as $$
  select string_agg(format('%s %s %s→%s', event, actor, from_status, to_status), ', ' order by id)
    from public.booking_events where booking_id = p_id
$$;

-- ── expire_pending_bookings（T4）────────────────────────────
create temp table t (name text primary key, id uuid);
insert into t values
  ('due',      pg_temp.mk('pending',   '2026-11-20 10:00+08', p_expires => '2026-11-12 09:00+08')),
  ('not_yet',  pg_temp.mk('pending',   '2026-11-20 11:00+08', p_expires => '2026-11-12 09:01+08')),
  ('confirmed',pg_temp.mk('confirmed', '2026-11-20 12:00+08', p_expires => '2026-11-12 08:00+08'));

select is(public.expire_pending_bookings('2026-11-12 09:00+08'), 1, 'expire: one booking processed');
select is(pg_temp.status((select id from t where name = 'due')), 'expired', 'expire: pending at expires_at becomes expired');
select is((select closed_at from public.bookings where id = (select id from t where name = 'due')),
  '2026-11-12 09:00+08'::timestamptz, 'expire: closed_at = now');
select is(pg_temp.events((select id from t where name = 'due')), 'expired system pending→expired', 'expire: system event logged');
select is((select type from public.notifications where data ->> 'booking_id' = (select id from t where name = 'due')::text),
  'booking_expired', 'expire: customer is notified');
select is(pg_temp.status((select id from t where name = 'not_yet')), 'pending', 'expire: before expires_at stays pending');
select is(pg_temp.status((select id from t where name = 'confirmed')), 'confirmed', 'expire: confirmed is untouched');
select is(public.expire_pending_bookings('2026-11-12 09:00+08'), 0, 'expire: running again does nothing');
delete from public.messages where booking_id in (select id from public.bookings); delete from public.bookings; delete from t;

-- ── complete_finished_bookings（T8）─────────────────────────
insert into t values
  ('ended',   pg_temp.mk('confirmed', '2026-11-12 08:30+08')),   -- 結束 09:00
  ('ongoing', pg_temp.mk('confirmed', '2026-11-12 09:00+08')),   -- 結束 09:30
  ('pending', pg_temp.mk('pending',   '2026-11-12 08:00+08'));

select is(public.complete_finished_bookings('2026-11-12 09:00+08'), 1, 'complete: one booking processed');
select is(pg_temp.status((select id from t where name = 'ended')), 'completed', 'complete: confirmed at ends_at becomes completed');
select is((select closed_at from public.bookings where id = (select id from t where name = 'ended')),
  null, 'complete: completed is not terminal, closed_at stays null');
select is(pg_temp.events((select id from t where name = 'ended')), 'completed system confirmed→completed', 'complete: system event logged');
select is(pg_temp.status((select id from t where name = 'ongoing')), 'confirmed', 'complete: not finished stays confirmed');
select is(pg_temp.status((select id from t where name = 'pending')), 'pending', 'complete: pending is never completed');
delete from public.messages where booking_id in (select id from public.bookings); delete from public.bookings; delete from t;

-- ── notify_expiring_soon ────────────────────────────────────
-- 現在 11/12 09:00
insert into t values
  ('soon',     pg_temp.mk('pending', '2026-11-20 10:00+08', '2026-11-12 06:00+08', '2026-11-12 09:30+08')),
  ('later',    pg_temp.mk('pending', '2026-11-20 11:00+08', '2026-11-12 06:00+08', '2026-11-12 10:30+08')),
  ('short',    pg_temp.mk('pending', '2026-11-20 12:00+08', '2026-11-12 08:40+08', '2026-11-12 09:30+08')),
  ('conf',     pg_temp.mk('confirmed', '2026-11-20 13:00+08', '2026-11-12 06:00+08', '2026-11-12 09:30+08'));

select is(public.notify_expiring_soon('2026-11-12 09:00+08'), 1, 'expiring_soon: one booking notified');
select is(pg_temp.events((select id from t where name = 'soon')), 'expiring_soon system pending→pending',
  'expiring_soon: event within 1h of expires_at, status unchanged');
select is((select user_id from public.notifications where type = 'booking_expiring_soon'),
  '00000000-0000-0000-0000-0000000000a1'::uuid, 'expiring_soon: owner is notified');
select is(pg_temp.events((select id from t where name = 'later')), null, 'expiring_soon: more than 1h left → not yet');
select is(pg_temp.events((select id from t where name = 'short')), null, 'expiring_soon: confirm window ≤ 1h → never sent');
select is(public.notify_expiring_soon('2026-11-12 09:10+08'), 0, 'expiring_soon: sent only once');
delete from public.messages where booking_id in (select id from public.bookings); delete from public.bookings; delete from t;

-- ── send_reminders ──────────────────────────────────────────
-- early：11/1 下單，11/13 10:00 開始；late：11/12 20:00 下單，11/13 11:00 開始（不足 24h）
insert into t values
  ('early', pg_temp.mk('confirmed', '2026-11-13 10:00+08', '2026-11-01 00:00+08')),
  ('late',  pg_temp.mk('confirmed', '2026-11-13 11:00+08', '2026-11-12 20:00+08')),
  ('pend',  pg_temp.mk('pending',   '2026-11-13 10:30+08', '2026-11-01 00:00+08'));

select is(public.send_reminders('2026-11-12 09:00+08'), 0, 'reminders: more than 24h before → nothing');
select is(public.send_reminders('2026-11-12 10:00+08'), 1, 'reminders: 24h before → one reminder');
select is(pg_temp.events((select id from t where name = 'early')), 'reminded_24h system confirmed→confirmed',
  'reminders: reminded_24h for a booking made well in advance');
select is(pg_temp.events((select id from t where name = 'late')), null,
  'reminders: no 24h reminder when booked less than 24h ahead');
select is(public.send_reminders('2026-11-12 10:05+08'), 0, 'reminders: 24h reminder sent only once');
select is(public.send_reminders('2026-11-13 09:00+08'), 1, 'reminders: 1h before → one reminder');
select is(public.send_reminders('2026-11-13 10:00+08'), 1, 'reminders: late booking also gets the 1h reminder');
select is(pg_temp.events((select id from t where name = 'early')),
  'reminded_24h system confirmed→confirmed, reminded_1h system confirmed→confirmed', 'reminders: 24h then 1h, once each');
select is(pg_temp.events((select id from t where name = 'pend')), null, 'reminders: pending bookings get no reminder');
delete from public.booking_events; delete from public.notifications;
-- 很晚才進入處理範圍（例如開始前 30 分才確認）：只發 1h，不補發 24h
select is(public.send_reminders('2026-11-13 10:30+08'), 1, 'reminders: inside the last hour only 1h is sent');
select is((select string_agg(event, ',') from public.booking_events), 'reminded_1h', 'reminders: no catch-up 24h reminder');
delete from public.messages where booking_id in (select id from public.bookings); delete from public.bookings; delete from t;

-- ── cleanup_old_notifications ──────────────────────────────
delete from public.notifications;
insert into public.notifications (user_id, type, title, body, read_at, created_at) values
  ('00000000-0000-0000-0000-0000000000c1', 'x', 'old read',   '-', '2026-08-01', '2026-08-01'),
  ('00000000-0000-0000-0000-0000000000c1', 'x', 'old unread', '-', null,         '2026-08-01'),
  ('00000000-0000-0000-0000-0000000000c1', 'x', 'new read',   '-', '2026-11-01', '2026-11-01');
select is(public.cleanup_old_notifications('2026-11-12 09:00+08'), 1, 'cleanup: deletes read notifications older than 90 days');
select is((select string_agg(title, ',' order by title) from public.notifications), 'new read,old unread',
  'cleanup: keeps unread and recent ones');

select ok(not has_function_privilege('authenticated', 'public.expire_pending_bookings(timestamptz)', 'execute'),
  'cron functions are not callable by app users');

select * from finish();
rollback;
