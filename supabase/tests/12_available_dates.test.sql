-- M4.3 get_available_dates（docs/05 §1）
-- 共用前提同 docs/05 §3：Asia/Taipei；週二～週六 10–12、13–19；現在 2026-11-12（四）09:00
begin;
create extension if not exists pgtap with schema extensions;
truncate public.profiles cascade;
select plan(14);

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
  ('00000000-0000-0000-0000-0000000000c1', 'x@test.dev');
insert into public.shops (id, owner_id, name, is_published) values
  ('00000000-0000-0000-0000-00000000aa01', '00000000-0000-0000-0000-0000000000a1', 'A 店', true);
insert into public.services (id, shop_id, name, duration_minutes, is_active) values
  ('00000000-0000-0000-0000-0000000005c1', '00000000-0000-0000-0000-00000000aa01', '剪髮', 30, true),
  ('00000000-0000-0000-0000-0000000005c3', '00000000-0000-0000-0000-00000000aa01', '下架', 30, false);
insert into public.business_hours (shop_id, weekday, open_time, close_time)
select '00000000-0000-0000-0000-00000000aa01', d, t.o::time, t.c::time
  from generate_series(2, 6) d, (values ('10:00', '12:00'), ('13:00', '19:00')) t(o, c);
update public.shop_settings
   set buffer_minutes = 10, lead_time_mode = 'minutes_before', lead_time_minutes = 120,
       booking_window_months = 3, daily_limit_per_customer = 1;

create function pg_temp.dates(
  p_month date,
  p_caller uuid default '00000000-0000-0000-0000-0000000000c1',
  p_service uuid default '00000000-0000-0000-0000-0000000005c1'
) returns jsonb language sql as $$
  select public._available_dates('00000000-0000-0000-0000-00000000aa01', p_service, p_month,
                                 p_caller, '2026-11-12 09:00+08')
$$;

-- 某天的 day_status
create function pg_temp.status_on(r jsonb, p_date date) returns text language sql as $$
  select e->>'day_status' from jsonb_array_elements(r) e where (e->>'date')::date = p_date
$$;

-- ── 回傳形狀 ────────────────────────────────────────────────
select is(jsonb_array_length(pg_temp.dates('2026-11-01')), 30, 'November has 30 entries');
select is(pg_temp.dates('2026-11-01')->0,
  '{"date": "2026-11-01", "day_status": "out_of_window"}'::jsonb, 'entries are {date, day_status} in date order');
select is(pg_temp.dates('2026-11-20'), pg_temp.dates('2026-11-01'), 'any day of the month gives the same result');
select is(jsonb_array_length(pg_temp.dates('2027-02-14')), 28, 'February 2027 has 28 entries');

-- ── 每一天的狀態 ────────────────────────────────────────────
select is(
  (select count(*)::int from jsonb_array_elements(pg_temp.dates('2026-11-01')) e
    where (e->>'date')::date < '2026-11-12' and e->>'day_status' = 'out_of_window'),
  11, 'days before today are out_of_window');
select is(pg_temp.status_on(pg_temp.dates('2026-11-01'), '2026-11-12'), 'open', 'today still has slots after 11:00');
select is(pg_temp.status_on(pg_temp.dates('2026-11-01'), '2026-11-16'), 'closed', 'Monday is closed');
select is(pg_temp.status_on(pg_temp.dates('2027-02-01'), '2027-02-13'), 'out_of_window', 'beyond the window');

-- 與 get_available_slots 逐日一致（含額滿、請假、每日上限）
insert into public.bookings (shop_id, customer_id, service_name, duration_minutes, buffer_minutes,
                             starts_at, ends_at, blocked_until, status)
values ('00000000-0000-0000-0000-00000000aa01', '00000000-0000-0000-0000-0000000000c1', '剪髮', 30, 10,
        '2026-11-14 10:00+08', '2026-11-14 10:30+08', '2026-11-14 11:00+08', 'pending');
insert into public.time_off (shop_id, starts_at, ends_at) values
  ('00000000-0000-0000-0000-00000000aa01', '2026-11-18 00:00+08', '2026-11-19 00:00+08');
select is(
  pg_temp.dates('2026-11-01'),
  (select jsonb_agg(jsonb_build_object('date', d::date, 'day_status',
            public._available_slots('00000000-0000-0000-0000-00000000aa01', '00000000-0000-0000-0000-0000000005c1',
                                    d::date, '00000000-0000-0000-0000-0000000000c1', '2026-11-12 09:00+08')->>'day_status')
            order by d)
     from generate_series(date '2026-11-01', date '2026-11-30', interval '1 day') d),
  'every day matches get_available_slots');
select is(pg_temp.status_on(pg_temp.dates('2026-11-01'), '2026-11-14'), 'limit_reached', 'day with own booking is limit_reached');
select is(pg_temp.status_on(pg_temp.dates('2026-11-01'), '2026-11-18'), 'closed', 'full-day time off is closed');

-- ── 錯誤與權限 ──────────────────────────────────────────────
select throws_ok(
  $$select pg_temp.dates('2026-11-01', p_service => '00000000-0000-0000-0000-0000000005c3')$$,
  'P0001', 'SERVICE_NOT_AVAILABLE', 'inactive service');

select throws_ok(
  $$select public.get_available_dates('00000000-0000-0000-0000-00000000aa01',
      '00000000-0000-0000-0000-0000000005c1', '2026-11-01')$$,
  'P0001', 'NOT_AUTHENTICATED', 'requires login');

select pg_temp.login('00000000-0000-0000-0000-0000000000c1');
select is(
  jsonb_array_length(public.get_available_dates('00000000-0000-0000-0000-00000000aa01',
    '00000000-0000-0000-0000-0000000005c1', '2026-11-01')),
  30, 'logged-in customer can query a month');
select pg_temp.logout();

select * from finish();
rollback;
