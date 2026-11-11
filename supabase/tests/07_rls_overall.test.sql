-- M2.8 public_profiles 與全部表的 RLS 總檢查
begin;
create extension if not exists pgtap with schema extensions;
-- 清空 seed.sql 的資料，讓測試從空的狀態開始（交易結束會 rollback，seed 不受影響）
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

-- ── 總檢查 ──────────────────────────────────────────────────
select is(
  (select coalesce(array_agg(c.relname::text order by c.relname), '{}')
     from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and c.relkind = 'r' and not c.relrowsecurity),
  '{}'::text[], 'every table in public has RLS enabled');

select is(
  (select coalesce(array_agg(distinct table_name::text order by table_name::text), '{}')
     from information_schema.role_table_grants
    where grantee = 'anon' and table_schema = 'public'
      and privilege_type in ('INSERT', 'UPDATE', 'DELETE', 'TRUNCATE')),
  '{}'::text[], 'anon has no write privileges on any public table');

select is(
  (select coalesce(array_agg(distinct table_name::text order by table_name::text), '{}')
     from information_schema.role_table_grants
    where grantee in ('anon', 'authenticated') and table_schema = 'public'
      and privilege_type = 'TRUNCATE'),
  '{}'::text[], 'nobody can truncate tables');

select is(
  (select coalesce(array_agg(distinct table_name::text order by table_name::text), '{}')
     from information_schema.role_table_grants
    where grantee = 'authenticated' and table_schema = 'public'
      and table_name in ('bookings', 'booking_events', 'time_off', 'messages', 'conversations')
      and privilege_type in ('INSERT', 'UPDATE')),
  '{}'::text[], 'business-rule tables are not writable by the app (RPC only, docs/02 §2)');

-- ── public_profiles ─────────────────────────────────────────
insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-000000000101', 'owner@test.dev',    '{"name": "店長"}'),
  ('00000000-0000-0000-0000-000000000102', 'booked@test.dev',   '{"name": "預約過的客人"}'),
  ('00000000-0000-0000-0000-000000000103', 'chatted@test.dev',  '{"name": "只有對話的客人"}'),
  ('00000000-0000-0000-0000-000000000104', 'stranger@test.dev', '{"name": "陌生人"}');
update public.profiles set phone = '0911000000';
insert into public.shops (id, owner_id, name, is_published) values
  ('00000000-0000-0000-0000-0000000001f0', '00000000-0000-0000-0000-000000000101', 'Shop', true);
insert into public.bookings (shop_id, customer_id, service_name, duration_minutes, buffer_minutes,
                             starts_at, ends_at, blocked_until, status)
values ('00000000-0000-0000-0000-0000000001f0', '00000000-0000-0000-0000-000000000102', '剪髮', 30, 0,
        '2030-01-07 10:00+08', '2030-01-07 10:30+08', '2030-01-07 10:30+08', 'cancelled');
insert into public.conversations (shop_id, customer_id) values
  ('00000000-0000-0000-0000-0000000001f0', '00000000-0000-0000-0000-000000000103');

select has_column('public', 'public_profiles', 'display_name', 'public_profiles exposes display_name');
select hasnt_column('public', 'public_profiles', 'phone', 'public_profiles never exposes phone');

select pg_temp.login('00000000-0000-0000-0000-000000000101');
select results_eq(
  'select display_name from public.public_profiles order by display_name',
  $$values ('只有對話的客人'::text), ('店長'), ('預約過的客人')$$,
  'owner sees self and customers who booked or chatted (even cancelled bookings)');
select pg_temp.logout();

select pg_temp.login('00000000-0000-0000-0000-000000000102');
select results_eq(
  'select display_name from public.public_profiles order by display_name',
  $$values ('店長'::text), ('預約過的客人')$$,
  'customer sees self and the owner of a shop they booked');
select is((select count(*)::int from public.profiles), 1, 'base profiles table still shows only self');
select pg_temp.logout();

select pg_temp.login('00000000-0000-0000-0000-000000000103');
select results_eq(
  'select display_name from public.public_profiles order by display_name',
  $$values ('只有對話的客人'::text), ('店長')$$,
  'customer with only a conversation sees the owner');
select pg_temp.logout();

select pg_temp.login('00000000-0000-0000-0000-000000000104');
select results_eq(
  'select display_name from public.public_profiles',
  $$values ('陌生人'::text)$$,
  'stranger sees nobody else (not even the owner of a published shop)');
select pg_temp.logout();

set local role anon;
select throws_ok('select * from public.public_profiles', '42501', null, 'anon cannot read public_profiles');
reset role;

-- 刪除帳號後仍可看到匿名化名稱（M8.4）
update public.profiles set display_name = '已刪除的使用者', phone = null, deleted_at = now()
  where id = '00000000-0000-0000-0000-000000000102';
select pg_temp.login('00000000-0000-0000-0000-000000000101');
select ok(
  exists (select 1 from public.public_profiles where display_name = '已刪除的使用者'),
  'deleted users remain visible as anonymised name to past counterparts');
select pg_temp.logout();

select * from finish();
rollback;
