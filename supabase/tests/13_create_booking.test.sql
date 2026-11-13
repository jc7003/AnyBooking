-- M4.4 create_booking（docs/06 §3、docs/05 §3 G；G3 併發在 14_create_booking_concurrency）
-- 共用前提同 docs/05 §3：Asia/Taipei；週二～週六 10–12、13–19；緩衝 10；開始前 120 分；
-- 確認期限 12 小時；每日上限 1；現在 2026-11-12（四）09:00
begin;
create extension if not exists pgtap with schema extensions;
truncate public.profiles cascade;
select plan(20);

create function pg_temp.login(uid uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
end $$;
create function pg_temp.logout() returns void language plpgsql as $$
begin
  execute 'reset role';
  perform set_config('request.jwt.claims', '', true);
end $$;

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'owner-a@test.dev'),
  ('00000000-0000-0000-0000-0000000000c1', 'x@test.dev'),
  ('00000000-0000-0000-0000-0000000000c2', 'y@test.dev');
insert into public.shops (id, owner_id, name, is_published) values
  ('00000000-0000-0000-0000-00000000aa01', '00000000-0000-0000-0000-0000000000a1', 'A 店', true);
insert into public.services (id, shop_id, name, duration_minutes, price, is_active) values
  ('00000000-0000-0000-0000-0000000005c1', '00000000-0000-0000-0000-00000000aa01', '剪髮', 30, 500, true),
  ('00000000-0000-0000-0000-0000000005c3', '00000000-0000-0000-0000-00000000aa01', '下架', 30, null, false);
insert into public.business_hours (shop_id, weekday, open_time, close_time)
select '00000000-0000-0000-0000-00000000aa01', d, t.o::time, t.c::time
  from generate_series(2, 6) d, (values ('10:00', '12:00'), ('13:00', '19:00')) t(o, c);
update public.shop_settings
   set buffer_minutes = 10, lead_time_mode = 'minutes_before', lead_time_minutes = 120,
       booking_window_months = 3, confirm_timeout_hours = 12, daily_limit_per_customer = 1;

-- p_local：台北時間，例如 '2026-11-13 10:00'
create function pg_temp.create(
  p_local text,
  p_caller uuid default '00000000-0000-0000-0000-0000000000c1',
  p_now timestamptz default '2026-11-12 09:00+08',
  p_note text default null,
  p_service uuid default '00000000-0000-0000-0000-0000000005c1'
) returns public.bookings language sql as $$
  select * from public._create_booking('00000000-0000-0000-0000-00000000aa01', p_service,
    (p_local || '+08')::timestamptz, p_note, p_caller, p_now)
$$;

-- ── G9 成功建立 ─────────────────────────────────────────────
create temp table g9 as select * from pg_temp.create('2026-11-13 10:00', p_note => '  第一次來  ');

select is((select status::text from g9), 'pending', 'G9 status is pending');
select is((select expires_at from g9), '2026-11-12 21:00+08'::timestamptz,
  'G9 expires_at = now + 12h (earlier than starts_at)');
select is(
  (select (customer_id, service_id, service_name, duration_minutes, price, buffer_minutes)::text from g9),
  ('00000000-0000-0000-0000-0000000000c1'::uuid, '00000000-0000-0000-0000-0000000005c1'::uuid,
   '剪髮', 30, 500, 10)::text,
  'G9 snapshot of service and buffer');
select is(
  (select (starts_at, ends_at, blocked_until)::text from g9),
  ('2026-11-13 10:00+08'::timestamptz, '2026-11-13 10:30+08'::timestamptz,
   '2026-11-13 11:00+08'::timestamptz)::text,
  'G9 ends_at = start + 30, blocked_until = ceil30(end + 10)');
select is((select customer_note from g9), '第一次來', 'G9 note is trimmed');

select is(
  (select count(*)::int from public.conversations
    where shop_id = '00000000-0000-0000-0000-00000000aa01' and customer_id = '00000000-0000-0000-0000-0000000000c1'),
  1, 'G9 a conversation is created');
select results_eq(
  $$select event, actor::text, actor_id, from_status::text, to_status::text
      from public.booking_events where booking_id = (select id from g9)$$,
  $$values ('created', 'customer', '00000000-0000-0000-0000-0000000000c1'::uuid, null::text, 'pending')$$,
  'G9 a created event is recorded');

select pg_temp.create('2026-11-14 10:00');
select is(
  (select count(*)::int from public.conversations where customer_id = '00000000-0000-0000-0000-0000000000c1'),
  1, 'a second booking reuses the same conversation');
delete from public.messages where booking_id in (select id from public.bookings); delete from public.bookings;

-- ── G10 期限不超過開始時間 ──────────────────────────────────
select is(
  (select expires_at from pg_temp.create('2026-11-13 10:00', p_now => '2026-11-13 07:00+08')),
  '2026-11-13 10:00+08'::timestamptz,
  'G10 booked 3h before start with 12h timeout: expires_at = starts_at');
delete from public.messages where booking_id in (select id from public.bookings); delete from public.bookings;

-- ── 錯誤 ────────────────────────────────────────────────────
select throws_ok($$select pg_temp.create('2026-11-12 11:00', p_now => '2026-11-12 09:00:01+08')$$,
  'P0001', 'CUTOFF_PASSED', 'G1 lead time passed while the customer was on the screen');

select pg_temp.create('2026-11-13 10:00', '00000000-0000-0000-0000-0000000000c2');
select throws_ok($$select pg_temp.create('2026-11-13 10:30')$$,
  'P0001', 'SLOT_UNAVAILABLE', 'G2 slot was taken by someone else');
delete from public.messages where booking_id in (select id from public.bookings); delete from public.bookings;

select throws_ok($$select pg_temp.create('2026-11-13 10:10')$$,
  'P0001', 'INVALID_SLOT', 'G4 not on :00/:30');
select throws_ok($$select pg_temp.create('2026-11-13 08:00')$$,
  'P0001', 'INVALID_SLOT', 'G5 outside business hours');

select pg_temp.create('2026-11-13 13:00');
select throws_ok($$select pg_temp.create('2026-11-13 15:00')$$,
  'P0001', 'DAILY_LIMIT_REACHED', 'G6 daily limit reached');
delete from public.messages where booking_id in (select id from public.bookings); delete from public.bookings;

select throws_ok($$select pg_temp.create('2026-11-13 10:00', p_service => '00000000-0000-0000-0000-0000000005c3')$$,
  'P0001', 'SERVICE_NOT_AVAILABLE', 'G7 inactive service');
select throws_ok($$select pg_temp.create('2026-11-13 10:00', '00000000-0000-0000-0000-0000000000a1')$$,
  'P0001', 'NOT_ALLOWED', 'G8 owner cannot book their own shop');
select throws_ok($$select pg_temp.create('2026-11-13 10:00', p_note => repeat('字', 201))$$,
  'P0001', 'INVALID_INPUT', 'note over 200 characters');

-- ── 公開 RPC 與權限 ─────────────────────────────────────────
select throws_ok(
  $$select public.create_booking('00000000-0000-0000-0000-00000000aa01',
      '00000000-0000-0000-0000-0000000005c1', '2026-11-13 10:00+08')$$,
  'P0001', 'NOT_AUTHENTICATED', 'create_booking requires login');

select pg_temp.login('00000000-0000-0000-0000-0000000000a1');
select throws_ok(
  $$select public.create_booking('00000000-0000-0000-0000-00000000aa01',
      '00000000-0000-0000-0000-0000000005c1', '2026-11-13 10:00+08')$$,
  'P0001', 'NOT_ALLOWED', 'create_booking uses auth.uid() as the customer');
select throws_ok(
  $$select public._create_booking('00000000-0000-0000-0000-00000000aa01',
      '00000000-0000-0000-0000-0000000005c1', '2026-11-13 10:00+08', null,
      '00000000-0000-0000-0000-0000000000c2', now())$$,
  '42501', null, 'the internal version (injectable caller/now) is not callable from the app');
select pg_temp.logout();

select * from finish();
rollback;
