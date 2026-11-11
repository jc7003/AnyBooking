-- M2.3 shops、shop_settings
begin;
create extension if not exists pgtap with schema extensions;
-- 清空 seed.sql 的資料，讓測試從空的狀態開始（交易結束會 rollback，seed 不受影響）
truncate public.profiles cascade;
select plan(18);

-- 測試輔助：切換身分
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
  ('00000000-0000-0000-0000-0000000000b1', 'owner@test.dev'),
  ('00000000-0000-0000-0000-0000000000b2', 'other@test.dev');

-- ── 店家建立 ────────────────────────────────────────────────
select pg_temp.login('00000000-0000-0000-0000-0000000000b1');

select throws_ok(
  $$insert into public.shops (owner_id, name) values ('00000000-0000-0000-0000-0000000000b2', 'fake')$$,
  '42501', null, 'cannot create a shop owned by someone else');

insert into public.shops (owner_id, name) values ('00000000-0000-0000-0000-0000000000b1', '小明理髮');

select is((select count(*)::int from public.shops), 1, 'owner sees own unpublished shop');

select matches(
  (select share_code from public.shops),
  '^[a-z0-9]{8}$', 'share_code is 8 lowercase alphanumerics');

select throws_ok(
  $$insert into public.shops (owner_id, name) values ('00000000-0000-0000-0000-0000000000b1', 'second')$$,
  '23505', null, 'one shop per user');

-- ── 預設設定 ────────────────────────────────────────────────
select results_eq(
  $$select booking_window_months, buffer_minutes, lead_time_mode::text, lead_time_minutes,
           lead_time_prev_day_at, confirm_timeout_hours, daily_limit_per_customer
      from public.shop_settings$$,
  $$values (3, 10, 'minutes_before', 120, '21:00'::time, 12, null::int)$$,
  'creating a shop creates default settings');

update public.shop_settings set buffer_minutes = 15;
select is((select buffer_minutes from public.shop_settings), 15, 'owner can update settings');

select throws_ok(
  $$update public.shop_settings set buffer_minutes = 7$$,
  '23514', null, 'invalid buffer_minutes rejected by check constraint');

select throws_ok(
  $$update public.shops set share_code = 'aaaaaaaa'$$,
  '42501', null, 'owner cannot change share_code');

select throws_ok(
  $$update public.shops set owner_id = '00000000-0000-0000-0000-0000000000b2'$$,
  '42501', null, 'owner cannot transfer shop');

select throws_ok(
  $$delete from public.shops$$,
  '42501', null, 'owner cannot delete shop');

-- ── 其他使用者：未公開的店看不到 ─────────────────────────────
select pg_temp.logout();
select pg_temp.login('00000000-0000-0000-0000-0000000000b2');

select is((select count(*)::int from public.shops), 0, 'other user cannot see unpublished shop');

update public.shops set name = 'hacked';
update public.shop_settings set buffer_minutes = 0;

select pg_temp.logout();
select is((select name from public.shops), '小明理髮', 'other user cannot update shop');
select is((select buffer_minutes from public.shop_settings), 15, 'other user cannot update settings');

-- ── 公開後 ──────────────────────────────────────────────────
select pg_temp.login('00000000-0000-0000-0000-0000000000b1');
update public.shops set is_published = true;
select pg_temp.logout();

select pg_temp.login('00000000-0000-0000-0000-0000000000b2');
select is((select count(*)::int from public.shops), 1, 'other user sees published shop');
select is((select count(*)::int from public.shop_settings), 1, 'settings are readable by others');
select pg_temp.logout();

set local role anon;
select is((select count(*)::int from public.shops), 1, 'anon sees published shop (web share page)');
select throws_ok(
  $$insert into public.shops (owner_id, name) values ('00000000-0000-0000-0000-0000000000b2', 'x')$$,
  '42501', null, 'anon cannot create shops');
reset role;

select ok(
  (select bool_and(relrowsecurity) from pg_class
    where oid in ('public.shops'::regclass, 'public.shop_settings'::regclass)),
  'RLS enabled on shops and shop_settings');

select * from finish();
rollback;
