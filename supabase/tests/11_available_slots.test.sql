-- M4.2 時段計算（docs/05 §3 案例 A～F；G 的錯誤碼先以 _check_slot 驗證，完整 G 案例在 create_booking 測試）
begin;
create extension if not exists pgtap with schema extensions;
truncate public.profiles cascade;
select plan(55);

-- ── 帳號與身分切換 ──────────────────────────────────────────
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

-- a1 = A 店老闆、b1 = B 店老闆、x / y = 查詢的客人、z = 其他客人（已有預約的人）
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'owner-a@test.dev'),
  ('00000000-0000-0000-0000-0000000000b1', 'owner-b@test.dev'),
  ('00000000-0000-0000-0000-0000000000c1', 'x@test.dev'),
  ('00000000-0000-0000-0000-0000000000c2', 'y@test.dev'),
  ('00000000-0000-0000-0000-0000000000c3', 'z@test.dev');

-- 共用前提：Asia/Taipei；週二～週六 10–12、13–19；緩衝 10；開始前 120 分；3 個月；每日上限 1
insert into public.shops (id, owner_id, name, is_published) values
  ('00000000-0000-0000-0000-00000000aa01', '00000000-0000-0000-0000-0000000000a1', 'A 店', true),
  ('00000000-0000-0000-0000-00000000bb01', '00000000-0000-0000-0000-0000000000b1', 'B 店', true);
insert into public.services (id, shop_id, name, duration_minutes, is_active) values
  ('00000000-0000-0000-0000-0000000005c1', '00000000-0000-0000-0000-00000000aa01', '剪髮', 30, true),
  ('00000000-0000-0000-0000-0000000005c2', '00000000-0000-0000-0000-00000000aa01', '染髮', 60, true),
  ('00000000-0000-0000-0000-0000000005c3', '00000000-0000-0000-0000-00000000aa01', '下架', 30, false),
  ('00000000-0000-0000-0000-0000000005b1', '00000000-0000-0000-0000-00000000bb01', 'B 剪髮', 30, true);
insert into public.business_hours (shop_id, weekday, open_time, close_time)
select s, d, t.o::time, t.c::time
  from unnest(array['00000000-0000-0000-0000-00000000aa01'::uuid,
                    '00000000-0000-0000-0000-00000000bb01'::uuid]) s,
       generate_series(2, 6) d,
       (values ('10:00', '12:00'), ('13:00', '19:00')) t(o, c);
update public.shop_settings
   set buffer_minutes = 10, lead_time_mode = 'minutes_before', lead_time_minutes = 120,
       booking_window_months = 3, daily_limit_per_customer = 1;

-- ── 測試輔助 ────────────────────────────────────────────────
-- 預設值：A 店、剪髮、客人 X、現在 11/12 09:00
create function pg_temp.result(
  p_date date,
  p_service uuid default '00000000-0000-0000-0000-0000000005c1',
  p_caller uuid default '00000000-0000-0000-0000-0000000000c1',
  p_now timestamptz default '2026-11-12 09:00+08',
  p_shop uuid default '00000000-0000-0000-0000-00000000aa01'
) returns jsonb language sql as $$
  select public._available_slots(p_shop, p_service, p_date, p_caller, p_now)
$$;

-- 時段的開始時間（台北時間 HH:MI）
create function pg_temp.times(r jsonb) returns text[] language sql as $$
  select coalesce(array_agg(to_char((e->>'starts_at')::timestamptz at time zone 'Asia/Taipei', 'HH24:MI')
                            order by (e->>'starts_at')::timestamptz), '{}')
    from jsonb_array_elements(r->'slots') e
$$;

-- 只取上午（12:00 前）的時段
create function pg_temp.morning(r jsonb) returns text[] language sql as $$
  select coalesce(array_agg(t order by t), '{}') from unnest(pg_temp.times(r)) t where t < '12:00'
$$;

create function pg_temp.ts(p_date date, p_time time) returns timestamptz language sql as $$
  select public.local_to_ts(p_date, p_time, 'Asia/Taipei')
$$;

-- 新增一筆預約（佔用範圍依當時的緩衝計算，模擬建立時的快照）
create function pg_temp.book(
  p_date date, p_time time,
  p_status public.booking_status default 'confirmed',
  p_customer uuid default '00000000-0000-0000-0000-0000000000c3',
  p_dur int default 30,
  p_buffer int default 10,
  p_shop uuid default '00000000-0000-0000-0000-00000000aa01'
) returns void language sql as $$
  insert into public.bookings (shop_id, customer_id, service_name, duration_minutes, buffer_minutes,
                               starts_at, ends_at, blocked_until, status)
  values (p_shop, p_customer, '剪髮', p_dur, p_buffer,
          pg_temp.ts(p_date, p_time),
          pg_temp.ts(p_date, p_time) + make_interval(mins => p_dur),
          public.ceil_to_30min(pg_temp.ts(p_date, p_time) + make_interval(mins => p_dur + p_buffer)),
          p_status)
$$;

create function pg_temp.reset() returns void language sql as $$
  delete from public.messages where booking_id in (select id from public.bookings); delete from public.bookings;
  delete from public.time_off;
  delete from public.shop_blocks;
  update public.shop_settings
     set buffer_minutes = 10, lead_time_mode = 'minutes_before', lead_time_minutes = 120,
         booking_window_months = 3, daily_limit_per_customer = 1;
$$;

-- ── A. 基本產生 ─────────────────────────────────────────────
select is(pg_temp.times(pg_temp.result('2026-11-13')),
  array['10:00','10:30','11:00','11:30',
        '13:00','13:30','14:00','14:30','15:00','15:30','16:00','16:30','17:00','17:30','18:00','18:30'],
  'A1 haircut with no bookings: 16 slots');
select is(pg_temp.result('2026-11-13')->>'day_status', 'open', 'A1 day is open');

select is(pg_temp.times(pg_temp.result('2026-11-13', '00000000-0000-0000-0000-0000000005c2')),
  array['10:00','10:30','11:00',
        '13:00','13:30','14:00','14:30','15:00','15:30','16:00','16:30','17:00','17:30','18:00'],
  'A2 dye (60 min): 14 slots, 11:30 would cross lunch');

select is(pg_temp.result('2026-11-16'),
  '{"date": "2026-11-16", "day_status": "closed", "slots": []}'::jsonb,
  'A3 Monday is closed');

select ok('18:30' = any(pg_temp.times(pg_temp.result('2026-11-13'))),
  'A4 18:30 is bookable (buffer may pass closing time)');
select ok('11:30' = any(pg_temp.times(pg_temp.result('2026-11-13'))),
  'A5 11:30 is bookable (buffer may run into lunch)');

select is(
  (select pg_temp.result('2026-11-13')->'slots'->0),
  jsonb_build_object('starts_at', pg_temp.ts('2026-11-13', '10:00'),
                     'ends_at',   pg_temp.ts('2026-11-13', '10:30')),
  'each slot has starts_at and ends_at');

-- ── B. 與既有預約的衝突 ─────────────────────────────────────
select pg_temp.book('2026-11-13', '10:00');
select is(pg_temp.morning(pg_temp.result('2026-11-13')), array['11:00','11:30'],
  'B1 booking at 10:00 (blocks 10:00–11:00) leaves 11:00, 11:30');

update public.shop_settings set buffer_minutes = 0;
select ok(not '10:30' = any(pg_temp.times(pg_temp.result('2026-11-13'))),
  'B4 lowering buffer to 0 does not shrink the existing booking''s blocked range');
select pg_temp.reset();

select pg_temp.book('2026-11-13', '11:00');
select is(pg_temp.morning(pg_temp.result('2026-11-13')), array['10:00'],
  'B2 booking at 11:00 (blocks 11:00–12:00) leaves only 10:00');
select throws_ok(
  $$select public._check_slot('00000000-0000-0000-0000-00000000aa01', '00000000-0000-0000-0000-0000000005c1',
      pg_temp.ts('2026-11-13', '10:30'), '00000000-0000-0000-0000-0000000000c1', '2026-11-12 09:00+08')$$,
  'P0001', 'SLOT_UNAVAILABLE', 'B3 10:30 is unavailable because its buffer reaches 11:00');
select pg_temp.reset();

update public.shop_settings set buffer_minutes = 0;
select pg_temp.book('2026-11-13', '10:00', p_buffer => 0);
select ok('10:30' = any(pg_temp.times(pg_temp.result('2026-11-13'))),
  'B4b with buffer 0, a 10:00 booking blocks only 10:00–10:30');
select pg_temp.reset();

select pg_temp.book('2026-11-13', '10:00', 'pending');
select is(pg_temp.morning(pg_temp.result('2026-11-13')), array['11:00','11:30'],
  'B5 pending bookings also block');
select pg_temp.reset();

select pg_temp.book('2026-11-13', '10:00', 'cancelled');
select ok('10:00' = any(pg_temp.times(pg_temp.result('2026-11-13'))), 'B6 cancelled does not block');
select pg_temp.reset();
select pg_temp.book('2026-11-13', '10:00', 'rejected');
select ok('10:00' = any(pg_temp.times(pg_temp.result('2026-11-13'))), 'B6 rejected does not block');
select pg_temp.reset();
select pg_temp.book('2026-11-13', '10:00', 'expired');
select ok('10:00' = any(pg_temp.times(pg_temp.result('2026-11-13'))), 'B6 expired does not block');
select pg_temp.reset();

-- 10:00、11:00、13:00 … 18:00 各一筆，每筆佔用 1 小時 → 全部時段都被佔用
select pg_temp.book('2026-11-13', t::time)
  from unnest(array['10:00','11:00','13:00','14:00','15:00','16:00','17:00','18:00']) t;
select is(pg_temp.result('2026-11-13'),
  '{"date": "2026-11-13", "day_status": "full", "slots": []}'::jsonb,
  'B7 fully booked day is full');
select pg_temp.reset();

-- ── C. 最晚下單時間 ─────────────────────────────────────────
select is((pg_temp.times(pg_temp.result('2026-11-12')))[1], '11:00',
  'C1 today at 09:00 with 120 min lead: 10:00, 10:30 removed, 11:00 is first');
select is((pg_temp.times(pg_temp.result('2026-11-12', p_now => '2026-11-12 09:00:01+08')))[1], '11:30',
  'C2 at 09:00:01, 11:00 is also removed');

update public.shop_settings set lead_time_minutes = 0;
select is((pg_temp.times(pg_temp.result('2026-11-12', p_now => '2026-11-12 10:15+08')))[1], '10:30',
  'C3 no lead time at 10:15: 10:00 has passed, 10:30 is first');
select pg_temp.reset();

update public.shop_settings set lead_time_mode = 'previous_day_at', lead_time_prev_day_at = '21:00';
select is(cardinality(pg_temp.times(pg_temp.result('2026-11-13', p_now => '2026-11-12 21:00+08'))), 16,
  'C4 previous day 21:00: exactly 21:00:00 is still allowed');
select is(pg_temp.result('2026-11-13', p_now => '2026-11-12 21:00:01+08'),
  '{"date": "2026-11-13", "day_status": "cutoff", "slots": []}'::jsonb,
  'C5 at 21:00:01 the whole next day is cutoff');
select pg_temp.reset();

select is(pg_temp.result('2026-11-12', p_now => '2026-11-12 18:45+08')->>'day_status', 'cutoff',
  'C6 today at 18:45 everything is cutoff');

-- ── D. 可預約範圍 ───────────────────────────────────────────
select is(pg_temp.result('2027-02-12')->>'day_status', 'open',
  'D1 today + 3 months (2027-02-12, Fri) is open');
select is(pg_temp.result('2027-02-13'),
  '{"date": "2027-02-13", "day_status": "out_of_window", "slots": []}'::jsonb,
  'D2 2027-02-13 is out_of_window');
select is(pg_temp.result('2027-02-28', p_now => '2026-11-30 09:00+08')->>'day_status', 'closed',
  'D3 from 11/30, 2027-02-28 is within window (Sunday, so closed rather than out_of_window)');
select is(pg_temp.result('2026-11-11')->>'day_status', 'out_of_window', 'D4 yesterday is out_of_window');

-- ── E. 請假 ─────────────────────────────────────────────────
insert into public.time_off (shop_id, starts_at, ends_at) values
  ('00000000-0000-0000-0000-00000000aa01', pg_temp.ts('2026-11-13', '14:00'), pg_temp.ts('2026-11-13', '16:00'));
select is(
  (select array_agg(t order by t) from unnest(pg_temp.times(pg_temp.result('2026-11-13'))) t where t >= '13:00'),
  array['13:00','13:30','16:00','16:30','17:00','17:30','18:00','18:30'],
  'E1 time off 14–16, haircut: 13:30 ok, 14:00–15:30 removed, 16:00 ok');
select is(
  (select array_agg(t order by t)
     from unnest(pg_temp.times(pg_temp.result('2026-11-13', '00000000-0000-0000-0000-0000000005c2'))) t
    where t >= '13:00' and t < '16:00'),
  array['13:00'],
  'E2 time off 14–16, dye: 13:00 ok, 13:30 removed');
select is(pg_temp.result('2026-11-13')->>'day_status', 'open', 'E4 afternoon time off keeps the day open');
select is(pg_temp.morning(pg_temp.result('2026-11-13')), array['10:00','10:30','11:00','11:30'],
  'E4 morning slots are unaffected');
select pg_temp.reset();

insert into public.time_off (shop_id, starts_at, ends_at) values
  ('00000000-0000-0000-0000-00000000aa01', pg_temp.ts('2026-11-13', '00:00'), pg_temp.ts('2026-11-15', '00:00'));
select is(pg_temp.result('2026-11-13')->>'day_status', 'closed', 'E3 multi-day time off: 11/13 closed');
select is(pg_temp.result('2026-11-14')->>'day_status', 'closed', 'E3 multi-day time off: 11/14 closed');
select pg_temp.reset();

-- ── F. 每日上限與封鎖 ───────────────────────────────────────
select pg_temp.book('2026-11-13', '10:00', 'pending', '00000000-0000-0000-0000-0000000000c1');
select is(pg_temp.result('2026-11-13')->>'day_status', 'limit_reached', 'F1 X already has a booking: limit_reached');
select is(cardinality(pg_temp.times(pg_temp.result('2026-11-13'))), 14,
  'F1 slots are still returned (10:00, 10:30 taken by X''s own booking)');
select is(pg_temp.result('2026-11-13', p_caller => '00000000-0000-0000-0000-0000000000c2')->>'day_status', 'open',
  'F2 customer Y is not affected');
select is(pg_temp.result('2026-11-14')->>'day_status', 'open', 'F3 X on another day is open');
select is(pg_temp.result('2026-11-13', p_shop => '00000000-0000-0000-0000-00000000bb01',
                         p_service => '00000000-0000-0000-0000-0000000005b1')->>'day_status', 'open',
  'F6 the limit is per shop: shop B is open');
update public.bookings set status = 'cancelled', cancelled_by = 'customer';
select is(pg_temp.result('2026-11-13')->>'day_status', 'open', 'F4 cancelled booking frees the limit');
select pg_temp.reset();

update public.shop_settings set daily_limit_per_customer = null;
select pg_temp.book('2026-11-13', t::time, 'confirmed', '00000000-0000-0000-0000-0000000000c1')
  from unnest(array['10:00','13:00','15:00']) t;
select is(pg_temp.result('2026-11-13')->>'day_status', 'open', 'F5 no daily limit: 3 bookings still open');
select pg_temp.reset();

insert into public.shop_blocks (shop_id, customer_id) values
  ('00000000-0000-0000-0000-00000000aa01', '00000000-0000-0000-0000-0000000000c1');
select is(pg_temp.result('2026-11-13'),
  '{"date": "2026-11-13", "day_status": "blocked", "slots": []}'::jsonb,
  'F7 blocked customer gets blocked with no slots');
select pg_temp.reset();

-- ── 不可預約的店家／服務 ─────────────────────────────────────
select throws_ok(
  $$select pg_temp.result('2026-11-13', '00000000-0000-0000-0000-0000000005c3')$$,
  'P0001', 'SERVICE_NOT_AVAILABLE', 'inactive service');
select throws_ok(
  $$select pg_temp.result('2026-11-13', '00000000-0000-0000-0000-0000000005b1')$$,
  'P0001', 'SERVICE_NOT_AVAILABLE', 'service of another shop');
update public.shops set is_published = false where id = '00000000-0000-0000-0000-00000000aa01';
select throws_ok(
  $$select pg_temp.result('2026-11-13')$$,
  'P0001', 'SERVICE_NOT_AVAILABLE', 'unpublished shop');
update public.shops set is_published = true where id = '00000000-0000-0000-0000-00000000aa01';

-- ── _check_slot（create_booking 再驗證用）────────────────────
create function pg_temp.check(p_local text, p_now timestamptz default '2026-11-12 09:00+08')
returns void language sql as $$
  select public._check_slot('00000000-0000-0000-0000-00000000aa01', '00000000-0000-0000-0000-0000000005c1',
    (p_local || '+08')::timestamptz, '00000000-0000-0000-0000-0000000000c1', p_now)
$$;

select lives_ok($$select pg_temp.check('2026-11-13 10:00')$$, 'check_slot: a free slot passes');
select throws_ok($$select pg_temp.check('2026-11-12 10:30')$$,
  'P0001', 'CUTOFF_PASSED', 'check_slot (G1): past the lead time');
select throws_ok($$select pg_temp.check('2026-11-13 10:10')$$,
  'P0001', 'INVALID_SLOT', 'check_slot (G4): not on :00/:30');
select throws_ok($$select pg_temp.check('2026-11-13 12:00')$$,
  'P0001', 'INVALID_SLOT', 'check_slot (G5): during lunch break');
select throws_ok($$select pg_temp.check('2026-11-16 10:00')$$,
  'P0001', 'INVALID_SLOT', 'check_slot (G5): on a closed day');
select throws_ok($$select pg_temp.check('2027-02-13 10:00')$$,
  'P0001', 'OUT_OF_WINDOW', 'check_slot: beyond the booking window');

select pg_temp.book('2026-11-13', '13:00', 'pending', '00000000-0000-0000-0000-0000000000c1');
select throws_ok($$select pg_temp.check('2026-11-13 10:00')$$,
  'P0001', 'DAILY_LIMIT_REACHED', 'check_slot (G6): daily limit reached');
select pg_temp.reset();

insert into public.shop_blocks (shop_id, customer_id) values
  ('00000000-0000-0000-0000-00000000aa01', '00000000-0000-0000-0000-0000000000c1');
select throws_ok($$select pg_temp.check('2026-11-13 10:00')$$,
  'P0001', 'BLOCKED', 'check_slot: blocked customer');
select pg_temp.reset();

-- ── 公開 RPC 與權限 ─────────────────────────────────────────
select throws_ok(
  $$select public.get_available_slots('00000000-0000-0000-0000-00000000aa01',
      '00000000-0000-0000-0000-0000000005c1', '2026-11-13')$$,
  'P0001', 'NOT_AUTHENTICATED', 'get_available_slots requires login');

select pg_temp.login('00000000-0000-0000-0000-0000000000c1');
select is(
  (public.get_available_slots('00000000-0000-0000-0000-00000000aa01',
     '00000000-0000-0000-0000-0000000005c1', (current_date + 300))->>'day_status'),
  'out_of_window', 'get_available_slots works for a logged-in customer');
select throws_ok(
  $$select public._available_slots('00000000-0000-0000-0000-00000000aa01',
      '00000000-0000-0000-0000-0000000005c1', '2026-11-13', '00000000-0000-0000-0000-0000000000c2', now())$$,
  '42501', null, 'internal functions with injectable caller/now are not callable from the app');
select pg_temp.logout();

select * from finish();
rollback;
