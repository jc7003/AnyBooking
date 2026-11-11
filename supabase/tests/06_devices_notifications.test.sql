-- M2.7 devices、notifications
begin;
create extension if not exists pgtap with schema extensions;
-- 清空 seed.sql 的資料，讓測試從空的狀態開始（交易結束會 rollback，seed 不受影響）
truncate public.profiles cascade;
select plan(12);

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
  ('00000000-0000-0000-0000-0000000000f1', 'a@test.dev'),
  ('00000000-0000-0000-0000-0000000000f2', 'b@test.dev');
insert into public.devices (user_id, fcm_token, platform) values
  ('00000000-0000-0000-0000-0000000000f2', 'token-b', 'android');
insert into public.notifications (user_id, type, title, body) values
  ('00000000-0000-0000-0000-0000000000f1', 'booking_confirmed', '預約已確認', 'A 的通知'),
  ('00000000-0000-0000-0000-0000000000f2', 'booking_confirmed', '預約已確認', 'B 的通知');

select pg_temp.login('00000000-0000-0000-0000-0000000000f1');

-- ── devices ────────────────────────────────────────────────
select lives_ok(
  $$insert into public.devices (user_id, fcm_token, platform) values ('00000000-0000-0000-0000-0000000000f1', 'token-a', 'android')$$,
  'user registers own device');
select throws_ok(
  $$insert into public.devices (user_id, fcm_token, platform) values ('00000000-0000-0000-0000-0000000000f2', 'token-x', 'ios')$$,
  '42501', null, 'cannot register a device for someone else');
select throws_ok(
  $$insert into public.devices (user_id, fcm_token, platform) values ('00000000-0000-0000-0000-0000000000f1', 'token-y', 'web')$$,
  '23514', null, 'platform must be ios or android');
select is((select count(*)::int from public.devices), 1, 'user sees only own devices (tokens are private)');
delete from public.devices where fcm_token = 'token-b';

-- ── notifications ──────────────────────────────────────────
select is((select count(*)::int from public.notifications), 1, 'user sees only own notifications');
update public.notifications set read_at = now();
select isnt((select read_at from public.notifications), null, 'user can mark own notification read');
select throws_ok(
  $$update public.notifications set body = 'changed'$$,
  '42501', null, 'user cannot change notification content');
select throws_ok(
  $$insert into public.notifications (user_id, type, title, body) values ('00000000-0000-0000-0000-0000000000f1', 'x', 'x', 'x')$$,
  '42501', null, 'user cannot create notifications');
select throws_ok(
  $$delete from public.notifications$$,
  '42501', null, 'user cannot delete notifications');
select pg_temp.logout();

select is((select count(*)::int from public.devices where fcm_token = 'token-b'), 1, 'other user''s device was not deleted');
select is((select read_at from public.notifications where body = 'B 的通知'), null, 'other user''s notification untouched');

set local role anon;
select throws_ok('select * from public.devices', '42501', null, 'anon cannot read devices');
reset role;

select * from finish();
rollback;
