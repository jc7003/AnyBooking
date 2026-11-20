-- 移除對話 hide_conversation（docs/06 §4、docs/08 §1.8）
begin;
create extension if not exists pgtap with schema extensions;
truncate public.profiles cascade;
select plan(16);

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

-- o = 店家老闆、c = 客人、y = 無關的人
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'owner@test.dev'),
  ('00000000-0000-0000-0000-0000000000c1', 'c@test.dev'),
  ('00000000-0000-0000-0000-0000000000c2', 'y@test.dev');
insert into public.shops (id, owner_id, name, is_published) values
  ('00000000-0000-0000-0000-00000000aa01', '00000000-0000-0000-0000-0000000000a1', '阿哲理髮', true);
-- cc01：一般對話；cc02：對方（客人 y）已刪除帳號
insert into public.conversations (id, shop_id, customer_id) values
  ('00000000-0000-0000-0000-00000000cc01', '00000000-0000-0000-0000-00000000aa01', '00000000-0000-0000-0000-0000000000c1'),
  ('00000000-0000-0000-0000-00000000cc02', '00000000-0000-0000-0000-00000000aa01', '00000000-0000-0000-0000-0000000000c2');
select public._send_message('00000000-0000-0000-0000-00000000cc01', '你好', '00000000-0000-0000-0000-0000000000c1',
                            '2026-11-20 09:00+08');
select public._send_message('00000000-0000-0000-0000-00000000cc02', '再見', '00000000-0000-0000-0000-0000000000c2',
                            '2026-11-20 09:00+08');
update public.conversations set party_deleted_at = '2026-11-20 10:00+08'
 where id = '00000000-0000-0000-0000-00000000cc02';

-- 執行，回傳結果或錯誤碼
create function pg_temp.hide(p_caller uuid, p_conv uuid, p_at timestamptz default '2026-11-20 12:00+08')
returns text language plpgsql as $$
begin
  return public._hide_conversation(p_conv, p_caller, p_at);
exception when sqlstate 'P0001' then
  return sqlerrm;
end $$;

-- ── 權限 ─────────────────────────────────────────────────────
select ok(not has_function_privilege('authenticated', 'public._hide_conversation(uuid, uuid, timestamptz)', 'execute'),
          'internal function is not callable by the app');
select ok(has_function_privilege('authenticated', 'public.hide_conversation(uuid)', 'execute'),
          'authenticated can call hide_conversation');
select ok(not has_function_privilege('anon', 'public.hide_conversation(uuid)', 'execute'),
          'anon cannot call hide_conversation');

-- ── 一般對話：只隱藏自己這一方 ─────────────────────────────────
select is(pg_temp.hide('00000000-0000-0000-0000-0000000000c2', '00000000-0000-0000-0000-00000000cc01'),
          'NOT_FOUND', 'non participant gets NOT_FOUND');
select is(pg_temp.hide('00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-00000000cc01'),
          'hidden', 'customer hides the conversation');
select ok((select customer_hidden_at = '2026-11-20 12:00+08' and customer_last_read_at = '2026-11-20 12:00+08'
                  and merchant_hidden_at is null
             from public.conversations where id = '00000000-0000-0000-0000-00000000cc01'),
          'only the customer side is hidden and marked read');
select is((select count(*)::int from public.messages where conversation_id = '00000000-0000-0000-0000-00000000cc01'),
          1, 'messages kept');
select is(pg_temp.hide('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-00000000cc01'),
          'hidden', 'shop owner hides the conversation');
select ok((select merchant_hidden_at = '2026-11-20 12:00+08'
             from public.conversations where id = '00000000-0000-0000-0000-00000000cc01'),
          'merchant side hidden');
select is(pg_temp.hide('00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-00000000cc01',
                       '2026-11-20 13:00+08'),
          'hidden', 'hiding again is fine');

-- 隱藏後有新訊息：last_message_at 晚於隱藏時間（App 依此重新顯示）
select public._send_message('00000000-0000-0000-0000-00000000cc01', '在嗎', '00000000-0000-0000-0000-0000000000a1',
                            '2026-11-20 14:00+08');
select ok((select last_message_at > customer_hidden_at
             from public.conversations where id = '00000000-0000-0000-0000-00000000cc01'),
          'new message after hiding makes it visible again');

-- ── 對方已刪除帳號：刪除整個對話 ───────────────────────────────
select is(pg_temp.hide('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-00000000cc02'),
          'deleted', 'conversation with a deleted account is deleted');
select is((select count(*)::int from public.conversations where id = '00000000-0000-0000-0000-00000000cc02'),
          0, 'conversation row removed');
select is((select count(*)::int from public.messages where conversation_id = '00000000-0000-0000-0000-00000000cc02'),
          0, 'its messages removed');

-- ── 公開函式 ─────────────────────────────────────────────────
select throws_ok($$ select public.hide_conversation('00000000-0000-0000-0000-00000000cc01') $$,
                 'P0001', 'NOT_AUTHENTICATED', 'not logged in');
select pg_temp.login('00000000-0000-0000-0000-0000000000c1');
select is(public.hide_conversation('00000000-0000-0000-0000-00000000cc01'), 'hidden', 'public wrapper hides for the caller');
select pg_temp.logout();

select * from finish();
rollback;
