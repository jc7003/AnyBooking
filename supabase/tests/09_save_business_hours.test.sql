-- M3.4 RPC save_business_hours（docs/06 §11）
begin;
create extension if not exists pgtap with schema extensions;
truncate public.profiles cascade;
select plan(13);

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
  ('00000000-0000-0000-0000-0000000000e1', 'owner@test.dev'),
  ('00000000-0000-0000-0000-0000000000e2', 'other-owner@test.dev'),
  ('00000000-0000-0000-0000-0000000000e3', 'no-shop@test.dev');
insert into public.shops (id, owner_id, name) values
  ('00000000-0000-0000-0000-00000000f001', '00000000-0000-0000-0000-0000000000e1', 'A 店'),
  ('00000000-0000-0000-0000-00000000f002', '00000000-0000-0000-0000-0000000000e2', 'B 店');
insert into public.business_hours (shop_id, weekday, open_time, close_time) values
  ('00000000-0000-0000-0000-00000000f001', 1, '09:00', '18:00'),
  ('00000000-0000-0000-0000-00000000f002', 1, '10:00', '20:00');

-- ── 權限 ────────────────────────────────────────────────────
select throws_ok(
  $$select public.save_business_hours('[]')$$,
  'P0001', 'NOT_AUTHENTICATED', 'requires login');

select pg_temp.login('00000000-0000-0000-0000-0000000000e3');
select throws_ok(
  $$select public.save_business_hours('[]')$$,
  'P0001', 'NOT_FOUND', 'caller without a shop gets NOT_FOUND');

-- ── 取代整週 ────────────────────────────────────────────────
select pg_temp.login('00000000-0000-0000-0000-0000000000e1');

select results_eq(
  $$select weekday, open_time, close_time from public.save_business_hours(
      '[{"weekday": 2, "open_time": "10:00", "close_time": "12:00"},
        {"weekday": 2, "open_time": "13:00", "close_time": "19:30"},
        {"weekday": 6, "open_time": "10:00", "close_time": "17:00"}]')$$,
  $$values (2, '10:00'::time, '12:00'::time),
           (2, '13:00'::time, '19:30'::time),
           (6, '10:00'::time, '17:00'::time)$$,
  'replaces all hours and returns them in order');

select is(
  (select count(*)::int from public.business_hours
    where shop_id = '00000000-0000-0000-0000-00000000f001' and weekday = 1),
  0, 'old hours are removed');

select lives_ok(
  $$select public.save_business_hours(
      '[{"weekday": 3, "open_time": "10:00", "close_time": "12:00"},
        {"weekday": 3, "open_time": "12:00", "close_time": "14:00"}]')$$,
  'adjacent ranges [10:00,12:00) and [12:00,14:00) do not overlap');

-- ── 不合法的輸入：整筆不變 ─────────────────────────────────
select throws_ok(
  $$select public.save_business_hours(
      '[{"weekday": 4, "open_time": "10:00", "close_time": "14:00"},
        {"weekday": 4, "open_time": "13:00", "close_time": "18:00"}]')$$,
  'P0001', 'INVALID_INPUT', 'overlapping ranges on the same day');

select throws_ok(
  $$select public.save_business_hours('[{"weekday": 4, "open_time": "10:15", "close_time": "12:00"}]')$$,
  'P0001', 'INVALID_INPUT', 'times must be on :00 or :30');

select throws_ok(
  $$select public.save_business_hours('[{"weekday": 4, "open_time": "12:00", "close_time": "12:00"}]')$$,
  'P0001', 'INVALID_INPUT', 'close must be after open');

select throws_ok(
  $$select public.save_business_hours('[{"weekday": 8, "open_time": "10:00", "close_time": "12:00"}]')$$,
  'P0001', 'INVALID_INPUT', 'weekday must be 1..7');

select throws_ok(
  $$select public.save_business_hours('[{"weekday": 4, "open_time": "ten"}]')$$,
  'P0001', 'INVALID_INPUT', 'malformed entries');

select results_eq(
  $$select weekday, open_time from public.business_hours
     where shop_id = '00000000-0000-0000-0000-00000000f001' order by weekday, open_time$$,
  $$values (3, '10:00'::time), (3, '12:00'::time)$$,
  'a rejected save leaves the previous hours untouched');

-- ── 空陣列 = 全部公休；不影響其他店家 ─────────────────────────
select is(
  (select count(*)::int from public.save_business_hours('[]')),
  0, 'empty array clears all hours');

select pg_temp.logout();
select is(
  (select count(*)::int from public.business_hours
    where shop_id = '00000000-0000-0000-0000-00000000f002'),
  1, 'other shops are not affected');

select * from finish();
rollback;
