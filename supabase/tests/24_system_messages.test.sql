-- M7.2 booking_events trigger → 對話中的系統訊息（docs/04 §3、docs/06 §5）
-- 預約：2026-11-13（五）14:00–14:30（台北）
begin;
create extension if not exists pgtap with schema extensions;
truncate public.profiles cascade;
select plan(20);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'owner@test.dev'),
  ('00000000-0000-0000-0000-0000000000c1', 'x@test.dev');
insert into public.shops (id, owner_id, name, is_published) values
  ('00000000-0000-0000-0000-00000000aa01', '00000000-0000-0000-0000-0000000000a1', '阿哲理髮', true);
insert into public.services (id, shop_id, name, duration_minutes) values
  ('00000000-0000-0000-0000-0000000005c1', '00000000-0000-0000-0000-00000000aa01', '剪髮', 30);
insert into public.bookings (id, shop_id, customer_id, service_id, service_name, duration_minutes, buffer_minutes,
                             starts_at, ends_at, blocked_until, status, expires_at)
values ('00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-00000000aa01',
        '00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-0000000005c1', '剪髮', 30, 0,
        '2026-11-13 14:00+08', '2026-11-13 14:30+08', '2026-11-13 14:30+08', 'pending', '2026-11-13 02:00+08');

-- 寫入一筆事件，回傳這次產生的系統訊息內容（沒有則為 null）
create function pg_temp.ev(
  p_event text, p_actor public.actor_type default 'system', p_payload jsonb default '{}',
  p_at timestamptz default '2026-11-12 09:00+08'
) returns text language plpgsql as $$
declare r text;
begin
  delete from public.messages;
  insert into public.booking_events (booking_id, event, actor, payload, created_at)
  values ('00000000-0000-0000-0000-0000000000b1', p_event, p_actor, p_payload, p_at);
  select string_agg(body, e'\n') into r from public.messages;
  delete from public.booking_events;
  return r;
end $$;
create function pg_temp.conv() returns public.conversations language sql as $$
  select * from public.conversations
   where shop_id = '00000000-0000-0000-0000-00000000aa01' and customer_id = '00000000-0000-0000-0000-0000000000c1'
$$;

-- ── 對話不存在時自動建立 ─────────────────────────────────────
select is(pg_temp.ev('created', 'customer'), '已送出 11/13（五）14:00 剪髮的預約', 'created (T1)');
select isnt((pg_temp.conv()).id, null, 'conversation is created when missing');
select is((select format('%s|%s|%s', kind, sender_id, booking_id) from public.messages),
  'system||00000000-0000-0000-0000-0000000000b1', 'system message has no sender and links the booking');
select is((pg_temp.conv()).last_message_at, '2026-11-12 09:00+08'::timestamptz, 'last_message_at = event time');
select is((pg_temp.conv()).last_message_preview, '已送出 11/13（五）14:00 剪髮的預約', 'preview updated');
select is((pg_temp.conv()).customer_last_read_at, '2026-11-12 09:00+08'::timestamptz,
  'customer''s own action is not unread for the customer');
select is((pg_temp.conv()).merchant_last_read_at, null, 'merchant sees it as unread');

-- ── 每個事件 ─────────────────────────────────────────────────
select is(pg_temp.ev('confirmed', 'merchant', p_at => '2026-11-12 10:00+08'), '店家已確認預約', 'confirmed (T2)');
select is((pg_temp.conv()).merchant_last_read_at, '2026-11-12 10:00+08'::timestamptz, 'merchant action marks merchant read');
select is(pg_temp.ev('rejected', 'merchant'), '店家無法接受此預約', 'rejected (T3)');
select is(pg_temp.ev('rejected', 'merchant', '{"reason": "當天客滿"}'), '店家無法接受此預約：當天客滿', 'rejected with reason');
select is(pg_temp.ev('expired'), '預約因逾時未確認已失效', 'expired (T4)');
select is(pg_temp.ev('cancelled', 'customer'), '客人已取消預約', 'cancelled by customer (T5, T6)');
select is(pg_temp.ev('cancelled', 'merchant', '{"reason": "設備故障"}'), '店家已取消預約：設備故障', 'cancelled by merchant (T7)');
select is(pg_temp.ev('cancelled', 'merchant', '{"reason": "很抱歉，店家當天臨時休息。", "source": "time_off"}'),
  '很抱歉，店家當天臨時休息。', 'time off (T10): the shop''s message is the system message');
select is(pg_temp.ev('cancelled', 'system', p_at => '2026-11-12 11:00+08'), '對方帳號已刪除，預約已取消', 'account deleted (T11)');
select is((pg_temp.conv()).customer_last_read_at, '2026-11-12 09:00+08'::timestamptz,
  'system events leave both sides unread');

select is(array[pg_temp.ev('completed'), pg_temp.ev('no_show'), pg_temp.ev('expiring_soon'),
                pg_temp.ev('reminded_24h'), pg_temp.ev('reminded_1h')],
          array[null, null, null, null, null]::text[],
  'completed, no_show, expiring_soon and reminders write no system message');

-- 系統訊息不產生 new_message 通知；預約通知照常
select is((select count(*)::int from public.notifications where type = 'new_message'), 0,
  'system messages do not create new_message notifications');

select ok(not has_function_privilege('authenticated', 'public.render_system_message(public.booking_events)', 'execute'),
  'render_system_message is not callable by app users');

select * from finish();
rollback;
