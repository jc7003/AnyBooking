-- M2.6 conversations、messages、shop_blocks、reports
begin;
create extension if not exists pgtap with schema extensions;
-- 清空 seed.sql 的資料，讓測試從空的狀態開始（交易結束會 rollback，seed 不受影響）
truncate public.profiles cascade;
select plan(17);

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
  ('00000000-0000-0000-0000-0000000000e2', 'customer-a@test.dev'),
  ('00000000-0000-0000-0000-0000000000e3', 'customer-b@test.dev');
insert into public.shops (id, owner_id, name, is_published) values
  ('00000000-0000-0000-0000-00000000e0e0', '00000000-0000-0000-0000-0000000000e1', 'Shop', true);
insert into public.conversations (id, shop_id, customer_id) values
  ('00000000-0000-0000-0000-0000000ec0a0', '00000000-0000-0000-0000-00000000e0e0', '00000000-0000-0000-0000-0000000000e2'),
  ('00000000-0000-0000-0000-0000000ec0b0', '00000000-0000-0000-0000-00000000e0e0', '00000000-0000-0000-0000-0000000000e3');
insert into public.messages (conversation_id, sender_id, kind, body) values
  ('00000000-0000-0000-0000-0000000ec0a0', '00000000-0000-0000-0000-0000000000e2', 'text', '請問可以改時間嗎'),
  ('00000000-0000-0000-0000-0000000ec0a0', null, 'system', '已送出預約'),
  ('00000000-0000-0000-0000-0000000ec0b0', '00000000-0000-0000-0000-0000000000e3', 'text', 'B 的訊息');

-- ── 約束 ────────────────────────────────────────────────────
select throws_ok(
  $$insert into public.conversations (shop_id, customer_id)
    values ('00000000-0000-0000-0000-00000000e0e0', '00000000-0000-0000-0000-0000000000e2')$$,
  '23505', null, 'one conversation per customer and shop');
select throws_ok(
  $$insert into public.messages (conversation_id, sender_id, kind, body)
    values ('00000000-0000-0000-0000-0000000ec0a0', null, 'text', 'x')$$,
  '23514', null, 'text messages need a sender');
select throws_ok(
  $$insert into public.messages (conversation_id, sender_id, kind, body)
    values ('00000000-0000-0000-0000-0000000ec0a0', '00000000-0000-0000-0000-0000000000e2', 'system', 'x')$$,
  '23514', null, 'system messages have no sender');
select throws_ok(
  $$insert into public.messages (conversation_id, sender_id, body)
    values ('00000000-0000-0000-0000-0000000ec0a0', '00000000-0000-0000-0000-0000000000e2', '')$$,
  '23514', null, 'empty message body is rejected');
select throws_ok(
  format($$insert into public.messages (conversation_id, sender_id, body)
    values ('00000000-0000-0000-0000-0000000ec0a0', '00000000-0000-0000-0000-0000000000e2', %L)$$, repeat('字', 1001)),
  '23514', null, 'message body over 1000 characters is rejected');

-- ── 客人 A ──────────────────────────────────────────────────
select pg_temp.login('00000000-0000-0000-0000-0000000000e2');
select is((select count(*)::int from public.conversations), 1, 'customer A sees only own conversation');
select is((select count(*)::int from public.messages), 2, 'customer A sees only messages of own conversation');
select throws_ok(
  $$insert into public.messages (conversation_id, sender_id, body)
    values ('00000000-0000-0000-0000-0000000ec0a0', '00000000-0000-0000-0000-0000000000e2', 'hi')$$,
  '42501', null, 'messages cannot be inserted directly (RPC only)');
select throws_ok(
  $$insert into public.conversations (shop_id, customer_id)
    values ('00000000-0000-0000-0000-00000000e0e0', '00000000-0000-0000-0000-0000000000e3')$$,
  '42501', null, 'conversations cannot be created directly');
select is((select count(*)::int from public.shop_blocks), 0, 'customers cannot see block lists');
select throws_ok(
  $$insert into public.shop_blocks (shop_id, customer_id)
    values ('00000000-0000-0000-0000-00000000e0e0', '00000000-0000-0000-0000-0000000000e3')$$,
  '42501', null, 'customers cannot block on behalf of a shop');
select lives_ok(
  $$insert into public.reports (reporter_id, target_type, target_id, reason)
    values ('00000000-0000-0000-0000-0000000000e2', 'shop', '00000000-0000-0000-0000-00000000e0e0', '態度不佳')$$,
  'user can file a report');
select throws_ok(
  $$insert into public.reports (reporter_id, target_type, target_id, reason)
    values ('00000000-0000-0000-0000-0000000000e3', 'shop', 'x', 'fake')$$,
  '42501', null, 'cannot file a report as someone else');
select throws_ok(
  'select * from public.reports',
  '42501', null, 'reports are not readable by users');
select pg_temp.logout();

-- ── 店家 ────────────────────────────────────────────────────
select pg_temp.login('00000000-0000-0000-0000-0000000000e1');
select is((select count(*)::int from public.conversations), 2, 'owner sees all conversations of own shop');
insert into public.shop_blocks (shop_id, customer_id)
  values ('00000000-0000-0000-0000-00000000e0e0', '00000000-0000-0000-0000-0000000000e3');
select is((select count(*)::int from public.shop_blocks), 1, 'owner can block a customer');
delete from public.shop_blocks;
select is((select count(*)::int from public.shop_blocks), 0, 'owner can unblock');
select pg_temp.logout();

select * from finish();
rollback;
