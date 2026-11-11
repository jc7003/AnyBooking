-- M2.2 profiles + auth trigger
begin;
create extension if not exists pgtap with schema extensions;
-- 清空 seed.sql 的資料，讓測試從空的狀態開始（交易結束會 rollback，seed 不受影響）
truncate public.profiles cascade;
select plan(13);

-- 三種註冊方式
insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000000a1', 'email@test.dev', '{}'),
  ('00000000-0000-0000-0000-0000000000a2', 'google@test.dev', '{"full_name": "王小明", "name": "Ming"}'),
  ('00000000-0000-0000-0000-0000000000a3', 'apple@test.dev', '{"name": "  林小姐  "}');

-- ── trigger ─────────────────────────────────────────────────
select is(
  (select count(*)::int from public.profiles where id in (
    '00000000-0000-0000-0000-0000000000a1',
    '00000000-0000-0000-0000-0000000000a2',
    '00000000-0000-0000-0000-0000000000a3')),
  3, 'signup creates a profile for every new user');
select is(
  (select display_name from public.profiles where id = '00000000-0000-0000-0000-0000000000a1'),
  '', 'email signup: display_name is empty (needs S03)');
select is(
  (select display_name from public.profiles where id = '00000000-0000-0000-0000-0000000000a2'),
  '王小明', 'oauth signup: prefers full_name');
select is(
  (select display_name from public.profiles where id = '00000000-0000-0000-0000-0000000000a3'),
  '林小姐', 'oauth signup: falls back to trimmed name');

select ok(
  (select relrowsecurity from pg_class where oid = 'public.profiles'::regclass),
  'RLS is enabled on profiles');

-- ── 以使用者 a1 的身分 ──────────────────────────────────────
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000000a1", "role": "authenticated"}', true);

select results_eq(
  'select id from public.profiles',
  $$values ('00000000-0000-0000-0000-0000000000a1'::uuid)$$,
  'user sees only their own profile');

update public.profiles set display_name = 'Owen', phone = '0912345678'
  where id = '00000000-0000-0000-0000-0000000000a1';
select is(
  (select display_name from public.profiles where id = '00000000-0000-0000-0000-0000000000a1'),
  'Owen', 'user can update own display_name');

update public.profiles set display_name = 'hacked'
  where id = '00000000-0000-0000-0000-0000000000a2';
select is(
  (select display_name from public.profiles where id = '00000000-0000-0000-0000-0000000000a2'),
  null, 'other user''s profile stays invisible after update attempt');

select throws_ok(
  $$update public.profiles set deleted_at = now() where id = '00000000-0000-0000-0000-0000000000a1'$$,
  '42501', null, 'user cannot change deleted_at');

select throws_ok(
  $$insert into public.profiles (id, display_name) values ('00000000-0000-0000-0000-0000000000ff', 'x')$$,
  '42501', null, 'user cannot insert profiles directly');

select throws_ok(
  $$delete from public.profiles where id = '00000000-0000-0000-0000-0000000000a1'$$,
  '42501', null, 'user cannot delete own profile');

-- 回到管理者確認別人的資料真的沒被改
reset role;
select is(
  (select display_name from public.profiles where id = '00000000-0000-0000-0000-0000000000a2'),
  '王小明', 'other user''s profile was not modified');

-- ── 未登入（anon）──────────────────────────────────────────
set local role anon;
select throws_ok(
  'select * from public.profiles',
  '42501', null, 'anon cannot read profiles');

select * from finish();
rollback;
