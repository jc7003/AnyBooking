-- M7.1 對話 RPC（docs/06 §5、docs/07 §1.2、docs/08 §1）
begin;
create extension if not exists pgtap with schema extensions;
truncate public.profiles cascade;
select plan(32);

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

-- o = 店家老闆、x = 客人（有預約）、y = 無關的人（沒有預約）
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'owner@test.dev'),
  ('00000000-0000-0000-0000-0000000000c1', 'x@test.dev'),
  ('00000000-0000-0000-0000-0000000000c2', 'y@test.dev');
update public.profiles set display_name = '王小明' where id = '00000000-0000-0000-0000-0000000000c1';
insert into public.shops (id, owner_id, name, is_published) values
  ('00000000-0000-0000-0000-00000000aa01', '00000000-0000-0000-0000-0000000000a1', '阿哲理髮', true);
insert into public.services (id, shop_id, name, duration_minutes) values
  ('00000000-0000-0000-0000-0000000005c1', '00000000-0000-0000-0000-00000000aa01', '剪髮', 30);
insert into public.bookings (shop_id, customer_id, service_id, service_name, duration_minutes, buffer_minutes,
                             starts_at, ends_at, blocked_until, status, expires_at)
values ('00000000-0000-0000-0000-00000000aa01', '00000000-0000-0000-0000-0000000000c1',
        '00000000-0000-0000-0000-0000000005c1', '剪髮', 30, 0,
        '2026-11-13 10:00+08', '2026-11-13 10:30+08', '2026-11-13 10:30+08', 'cancelled', '2026-11-12 21:00+08');
insert into public.conversations (id, shop_id, customer_id) values
  ('00000000-0000-0000-0000-00000000cc01', '00000000-0000-0000-0000-00000000aa01',
   '00000000-0000-0000-0000-0000000000c1');

-- 執行，成功回傳 'OK'，失敗回傳錯誤碼
create function pg_temp.send(p_caller uuid, p_body text, p_at timestamptz default '2026-11-12 09:00+08',
                             p_conv uuid default '00000000-0000-0000-0000-00000000cc01')
returns text language plpgsql as $$
begin
  perform public._send_message(p_conv, p_body, p_caller, p_at);
  return 'OK';
exception when others then
  return sqlerrm;
end $$;
create function pg_temp.conv() returns public.conversations language sql as $$
  select * from public.conversations where id = '00000000-0000-0000-0000-00000000cc01'
$$;

-- ── send_message ────────────────────────────────────────────
select is(pg_temp.send('00000000-0000-0000-0000-0000000000c1', '  請問可以改時間嗎？  '), 'OK', 'send: customer can send');
select is((select format('%s|%s|%s', sender_id, kind, body) from public.messages order by id desc limit 1),
  '00000000-0000-0000-0000-0000000000c1|text|請問可以改時間嗎？', 'send: message stored trimmed');
select is((pg_temp.conv()).last_message_at, '2026-11-12 09:00+08'::timestamptz, 'send: last_message_at updated');
select is((pg_temp.conv()).last_message_preview, '請問可以改時間嗎？', 'send: preview updated');
select is((pg_temp.conv()).customer_last_read_at, '2026-11-12 09:00+08'::timestamptz,
  'send: sender''s own message is read');
select is((pg_temp.conv()).merchant_last_read_at, null, 'send: recipient still unread');
select is((select format('%s|%s|%s|%s', user_id, type, title, body) from public.notifications order by id desc limit 1),
  '00000000-0000-0000-0000-0000000000a1|new_message|王小明|請問可以改時間嗎？', 'send: owner gets new_message from the customer');
select is((select data from public.notifications order by id desc limit 1),
  '{"route": "/chats/00000000-0000-0000-0000-00000000cc01", "conversation_id": "00000000-0000-0000-0000-00000000cc01"}'::jsonb,
  'send: notification routes to the conversation');

select is(pg_temp.send('00000000-0000-0000-0000-0000000000a1', '可以喔！', '2026-11-12 09:05+08'), 'OK', 'send: owner can reply');
select is((select format('%s|%s|%s', user_id, title, body) from public.notifications order by id desc limit 1),
  '00000000-0000-0000-0000-0000000000c1|阿哲理髮|可以喔！', 'send: customer gets new_message titled with the shop name');
select is((pg_temp.conv()).merchant_last_read_at, '2026-11-12 09:05+08'::timestamptz, 'send: owner reply marks owner read');

select is(pg_temp.send('00000000-0000-0000-0000-0000000000a1', repeat('長', 60)), 'OK', 'send: long message');
select is((select body from public.notifications order by id desc limit 1), repeat('長', 50) || '…',
  'send: notification body is the first 50 chars with an ellipsis');
select is(pg_temp.send('00000000-0000-0000-0000-0000000000a1', repeat('長', 1000)), 'OK', 'send: 1000 chars is fine');
select is(char_length((pg_temp.conv()).last_message_preview), 100, 'send: preview keeps the first 100 chars');

select is(pg_temp.send('00000000-0000-0000-0000-0000000000a1', '   '), 'INVALID_INPUT', 'send: blank → INVALID_INPUT');
select is(pg_temp.send('00000000-0000-0000-0000-0000000000a1', repeat('長', 1001)), 'INVALID_INPUT', 'send: over 1000 → INVALID_INPUT');
select is(pg_temp.send('00000000-0000-0000-0000-0000000000c2', '你好'), 'NOT_FOUND', 'send: outsider → NOT_FOUND');
select is(pg_temp.send('00000000-0000-0000-0000-0000000000c1', '你好', p_conv => gen_random_uuid()), 'NOT_FOUND',
  'send: unknown conversation → NOT_FOUND');

-- 被封鎖
insert into public.shop_blocks (shop_id, customer_id) values
  ('00000000-0000-0000-0000-00000000aa01', '00000000-0000-0000-0000-0000000000c1');
select is(pg_temp.send('00000000-0000-0000-0000-0000000000c1', '為什麼？'), 'BLOCKED', 'send: blocked customer → BLOCKED');
select is(pg_temp.send('00000000-0000-0000-0000-0000000000a1', '抱歉'), 'OK', 'send: owner can still message a blocked customer');
delete from public.shop_blocks;

-- ── mark_conversation_read ──────────────────────────────────
select public._mark_conversation_read('00000000-0000-0000-0000-00000000cc01',
  '00000000-0000-0000-0000-0000000000c1', '2026-11-12 10:00+08');
select is((pg_temp.conv()).customer_last_read_at, '2026-11-12 10:00+08'::timestamptz, 'read: customer side updated');
select public._mark_conversation_read('00000000-0000-0000-0000-00000000cc01',
  '00000000-0000-0000-0000-0000000000a1', '2026-11-12 10:01+08');
select is((pg_temp.conv()).merchant_last_read_at, '2026-11-12 10:01+08'::timestamptz, 'read: owner side updated');
select throws_ok($$ select public._mark_conversation_read('00000000-0000-0000-0000-00000000cc01',
  '00000000-0000-0000-0000-0000000000c2', now()) $$, 'P0001', 'NOT_FOUND', 'read: outsider → NOT_FOUND');

-- ── get_or_create_conversation ──────────────────────────────
select is((public._get_or_create_conversation('00000000-0000-0000-0000-00000000aa01',
  '00000000-0000-0000-0000-0000000000c1')).id, '00000000-0000-0000-0000-00000000cc01'::uuid,
  'get_or_create: returns the existing conversation');
delete from public.messages; delete from public.conversations;
select is((public._get_or_create_conversation('00000000-0000-0000-0000-00000000aa01',
  '00000000-0000-0000-0000-0000000000c1')).customer_id, '00000000-0000-0000-0000-0000000000c1'::uuid,
  'get_or_create: creates one when there was a booking (even a cancelled one)');
select throws_ok($$ select public._get_or_create_conversation('00000000-0000-0000-0000-00000000aa01',
  '00000000-0000-0000-0000-0000000000c2') $$, 'P0001', 'NOT_ALLOWED', 'get_or_create: no booking → NOT_ALLOWED');
select throws_ok($$ select public._get_or_create_conversation('00000000-0000-0000-0000-00000000aa01',
  '00000000-0000-0000-0000-0000000000a1') $$, 'P0001', 'NOT_ALLOWED', 'get_or_create: owner of the shop → NOT_ALLOWED');

-- ── 公開函式 ────────────────────────────────────────────────
select throws_ok($$ select public.send_message(gen_random_uuid(), 'x') $$, 'P0001', 'NOT_AUTHENTICATED',
  'send_message requires login');
select pg_temp.login('00000000-0000-0000-0000-0000000000c1');
select is((public.send_message((select id from public.conversations), '你好')).body, '你好',
  'send_message works for a logged-in participant');
select lives_ok($$ select public.mark_conversation_read((select id from public.conversations)) $$,
  'mark_conversation_read works for a logged-in participant');
select throws_ok($$ select public._send_message(gen_random_uuid(), 'x', auth.uid(), now()) $$, '42501', null,
  'internal functions are not callable by app users');
select pg_temp.logout();

select * from finish();
rollback;
