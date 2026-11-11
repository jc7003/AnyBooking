-- M2.4 services、business_hours、time_off
begin;
create extension if not exists pgtap with schema extensions;
-- 清空 seed.sql 的資料，讓測試從空的狀態開始（交易結束會 rollback，seed 不受影響）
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
  ('00000000-0000-0000-0000-0000000000c1', 'owner@test.dev'),
  ('00000000-0000-0000-0000-0000000000c2', 'other@test.dev');
insert into public.shops (id, owner_id, name, is_published) values
  ('00000000-0000-0000-0000-00000000c0c0', '00000000-0000-0000-0000-0000000000c1', 'Shop', true);

-- ── 約束 ────────────────────────────────────────────────────
select pg_temp.login('00000000-0000-0000-0000-0000000000c1');

select lives_ok(
  $$insert into public.services (shop_id, name, duration_minutes, price)
    values ('00000000-0000-0000-0000-00000000c0c0', '剪髮', 30, 400)$$,
  'owner adds a 30-minute service');
select throws_ok(
  $$insert into public.services (shop_id, name, duration_minutes) values ('00000000-0000-0000-0000-00000000c0c0', 'x', 45)$$,
  '23514', null, 'duration not a multiple of 30 is rejected');
select throws_ok(
  $$insert into public.services (shop_id, name, duration_minutes) values ('00000000-0000-0000-0000-00000000c0c0', 'x', 510)$$,
  '23514', null, 'duration over 480 is rejected');
select throws_ok(
  $$insert into public.services (shop_id, name, duration_minutes, price) values ('00000000-0000-0000-0000-00000000c0c0', 'x', 30, -1)$$,
  '23514', null, 'negative price is rejected');

select lives_ok(
  $$insert into public.business_hours (shop_id, weekday, open_time, close_time) values
    ('00000000-0000-0000-0000-00000000c0c0', 1, '09:00', '12:00'),
    ('00000000-0000-0000-0000-00000000c0c0', 1, '12:00', '18:00')$$,
  'adjacent business hours are allowed');
select throws_ok(
  $$insert into public.business_hours (shop_id, weekday, open_time, close_time)
    values ('00000000-0000-0000-0000-00000000c0c0', 1, '17:30', '20:00')$$,
  '23P01', null, 'overlapping business hours are rejected');
select lives_ok(
  $$insert into public.business_hours (shop_id, weekday, open_time, close_time)
    values ('00000000-0000-0000-0000-00000000c0c0', 2, '10:00', '20:00')$$,
  'same hours on another weekday are allowed');
select throws_ok(
  $$insert into public.business_hours (shop_id, weekday, open_time, close_time)
    values ('00000000-0000-0000-0000-00000000c0c0', 3, '09:15', '12:00')$$,
  '23514', null, 'open_time not on :00/:30 is rejected');
select throws_ok(
  $$insert into public.business_hours (shop_id, weekday, open_time, close_time)
    values ('00000000-0000-0000-0000-00000000c0c0', 3, '12:00', '12:00')$$,
  '23514', null, 'close_time must be after open_time');
select throws_ok(
  $$insert into public.business_hours (shop_id, weekday, open_time, close_time)
    values ('00000000-0000-0000-0000-00000000c0c0', 8, '09:00', '12:00')$$,
  '23514', null, 'weekday must be 1..7');

select throws_ok(
  $$insert into public.time_off (shop_id, starts_at, ends_at)
    values ('00000000-0000-0000-0000-00000000c0c0', now() + interval '1 day', now() + interval '2 days')$$,
  '42501', null, 'owner cannot insert time_off directly (RPC only)');

-- 隱藏一個服務
insert into public.services (shop_id, name, duration_minutes, is_active)
  values ('00000000-0000-0000-0000-00000000c0c0', '停用的服務', 60, false);
select is((select count(*)::int from public.services), 2, 'owner sees inactive services');
select pg_temp.logout();

-- 管理者建立請假（模擬 RPC）
insert into public.time_off (shop_id, starts_at, ends_at, reason) values
  ('00000000-0000-0000-0000-00000000c0c0', now() + interval '1 day', now() + interval '2 days', '出國'),
  ('00000000-0000-0000-0000-00000000c0c0', now() - interval '2 days', now() - interval '1 day', '過去');

-- ── 其他使用者 ──────────────────────────────────────────────
select pg_temp.login('00000000-0000-0000-0000-0000000000c2');
select is((select count(*)::int from public.services), 1, 'customers see only active services');
select is((select count(*)::int from public.business_hours), 3, 'business hours are public');
select is((select count(*)::int from public.time_off), 0, 'customers cannot see time_off (reason is private)');
select throws_ok(
  $$insert into public.services (shop_id, name, duration_minutes) values ('00000000-0000-0000-0000-00000000c0c0', 'x', 30)$$,
  '42501', null, 'non-owner cannot add services');
delete from public.business_hours;
select pg_temp.logout();
select is((select count(*)::int from public.business_hours), 3, 'non-owner cannot delete business hours');

-- ── 擁有者刪除請假：只能刪未來的 ──────────────────────────────
select pg_temp.login('00000000-0000-0000-0000-0000000000c1');
delete from public.time_off;
select pg_temp.logout();
select results_eq(
  'select reason from public.time_off',
  $$values ('過去'::text)$$,
  'owner can delete future time_off only');

-- ── 店家未公開時，客人看不到服務 ─────────────────────────────
update public.shops set is_published = false;
set local role anon;
select is((select count(*)::int from public.services), 0, 'services of unpublished shops are hidden');
reset role;

select ok(
  (select bool_and(relrowsecurity) from pg_class
    where oid in ('public.services'::regclass, 'public.business_hours'::regclass, 'public.time_off'::regclass)),
  'RLS enabled on services, business_hours, time_off');

select * from finish();
rollback;
