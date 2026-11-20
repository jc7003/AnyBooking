-- M5.1 booking_events trigger → notifications（docs/07 §1.1）
-- 預約：2026-11-13（五）14:00–14:30（台北），expires_at 11/13 02:00
begin;
create extension if not exists pgtap with schema extensions;
truncate public.profiles cascade;
select plan(23);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'owner@test.dev'),
  ('00000000-0000-0000-0000-0000000000c1', 'x@test.dev');
update public.profiles set display_name = '王小明' where id = '00000000-0000-0000-0000-0000000000c1';
insert into public.shops (id, owner_id, name, address, is_published) values
  ('00000000-0000-0000-0000-00000000aa01', '00000000-0000-0000-0000-0000000000a1',
   '阿哲理髮', '台北市中山路 1 號', true);
insert into public.services (id, shop_id, name, duration_minutes) values
  ('00000000-0000-0000-0000-0000000005c1', '00000000-0000-0000-0000-00000000aa01', '剪髮', 30);
insert into public.conversations (id, shop_id, customer_id) values
  ('00000000-0000-0000-0000-00000000cc01', '00000000-0000-0000-0000-00000000aa01',
   '00000000-0000-0000-0000-0000000000c1');
insert into public.bookings (id, shop_id, customer_id, service_id, service_name, duration_minutes, buffer_minutes,
                             starts_at, ends_at, blocked_until, status, expires_at)
values ('00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-00000000aa01',
        '00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-0000000005c1', '剪髮', 30, 0,
        '2026-11-13 14:00+08', '2026-11-13 14:30+08', '2026-11-13 14:30+08', 'pending', '2026-11-13 02:00+08');

-- 寫入一筆事件，回傳這次產生的通知：「接收者|type|title|body|route」，多筆以換行分隔
create function pg_temp.ev(
  p_event text, p_actor public.actor_type default 'system', p_payload jsonb default '{}',
  p_at timestamptz default '2026-11-12 09:00+08'
) returns text language plpgsql as $$
declare r text;
begin
  delete from public.notifications;
  insert into public.booking_events (booking_id, event, actor, payload, created_at)
  values ('00000000-0000-0000-0000-0000000000b1', p_event, p_actor, p_payload, p_at);
  select string_agg(format('%s|%s|%s|%s|%s',
           case user_id when '00000000-0000-0000-0000-0000000000a1' then 'owner'
                        when '00000000-0000-0000-0000-0000000000c1' then 'customer' end,
           type, title, body, data ->> 'route'), e'\n' order by user_id)
    into r from public.notifications;
  delete from public.booking_events;
  return r;
end $$;

-- ── 時間格式 ─────────────────────────────────────────────────
select is(public.fmt_shop_datetime('2026-11-13 06:00Z', 'Asia/Taipei'), '11/13（五）14:00', 'fmt: M/d（E）HH:mm in shop timezone');
select is(public.fmt_shop_datetime('2026-01-04 01:05+08', 'Asia/Taipei'), '1/4（日）01:05', 'fmt: no leading zeros on month/day, Sunday');
select is(public.fmt_shop_short('2026-11-12 18:00Z', 'Asia/Taipei'), '11/13 02:00', 'fmt short: M/d HH:mm');

-- ── 每個事件 ─────────────────────────────────────────────────
select is(pg_temp.ev('created', 'customer'),
  'owner|booking_created|新預約待確認|王小明 預約 11/13（五）14:00 剪髮，請於 11/13 02:00 前確認|/merchant/bookings/00000000-0000-0000-0000-0000000000b1',
  'created → owner');
select is(pg_temp.ev('confirmed', 'merchant'),
  'customer|booking_confirmed|預約已確認|阿哲理髮 已確認 11/13（五）14:00 剪髮|/bookings/00000000-0000-0000-0000-0000000000b1',
  'confirmed → customer');
select is(pg_temp.ev('rejected', 'merchant', '{"reason": "當天客滿"}'),
  'customer|booking_rejected|預約未成立|阿哲理髮 無法接受 11/13（五）14:00 的預約：當天客滿|/bookings/00000000-0000-0000-0000-0000000000b1',
  'rejected with reason → customer');
select is(pg_temp.ev('rejected', 'merchant'),
  'customer|booking_rejected|預約未成立|阿哲理髮 無法接受 11/13（五）14:00 的預約|/bookings/00000000-0000-0000-0000-0000000000b1',
  'rejected without reason omits the suffix');
select is(pg_temp.ev('expired'),
  'customer|booking_expired|預約已失效|店家未於期限內回應，11/13（五）14:00 的時段已釋放|/shops/00000000-0000-0000-0000-00000000aa01',
  'expired → customer, routes to the shop page');
select is(pg_temp.ev('cancelled', 'customer'),
  'owner|booking_cancelled|預約已取消|王小明 已取消 11/13（五）14:00 剪髮|/merchant/bookings/00000000-0000-0000-0000-0000000000b1',
  'cancelled by customer → owner');
select is(pg_temp.ev('cancelled', 'merchant', '{"reason": "設備故障"}'),
  'customer|booking_cancelled|預約已取消|阿哲理髮 已取消 11/13（五）14:00 剪髮：設備故障|/bookings/00000000-0000-0000-0000-0000000000b1',
  'cancelled by merchant → customer with reason');
select is(pg_temp.ev('cancelled', 'merchant', '{"reason": "家中有事", "source": "time_off"}'),
  'customer|booking_cancelled_time_off|店家臨時休息|阿哲理髮 11/13 臨時休息，你的預約已取消：家中有事|/chats/00000000-0000-0000-0000-00000000cc01',
  'cancelled by time off → customer, routes to the conversation');
select is(pg_temp.ev('cancelled', 'system', '{"source": "account_deleted", "deleted_user": "00000000-0000-0000-0000-0000000000c1"}'),
  'owner|booking_cancelled|預約已取消|王小明 的 11/13（五）14:00 剪髮 預約已取消（對方帳號已刪除）|',
  'customer deleted account → only the owner, no route');
select is(pg_temp.ev('cancelled', 'system', '{"source": "account_deleted", "deleted_user": "00000000-0000-0000-0000-0000000000a1"}'),
  'customer|booking_cancelled|預約已取消|阿哲理髮 11/13（五）14:00 剪髮 的預約已取消（對方帳號已刪除）|',
  'owner deleted account → only the customer, no route');
select is(pg_temp.ev('expiring_soon'),
  'owner|booking_expiring_soon|預約即將逾時|王小明 的預約將在 1 小時後失效，請盡快確認|/merchant/bookings/00000000-0000-0000-0000-0000000000b1',
  'expiring_soon → owner');
select is(pg_temp.ev('reminded_24h', 'system', '{}', '2026-11-12 14:00+08'),
  'customer|reminder_24h|明天有預約|明天 14:00 阿哲理髮 剪髮|/bookings/00000000-0000-0000-0000-0000000000b1',
  'reminded_24h → customer, "明天" when the booking is the next day');
select is(pg_temp.ev('reminded_24h', 'system', '{}', '2026-11-13 00:05+08'),
  'customer|reminder_24h|明天有預約|11/13（五）14:00 阿哲理髮 剪髮|/bookings/00000000-0000-0000-0000-0000000000b1',
  'reminded_24h sent on the same day falls back to the full date');
select is(pg_temp.ev('reminded_1h'),
  'customer|reminder_1h|預約即將開始|14:00 阿哲理髮 剪髮，地址：台北市中山路 1 號|/bookings/00000000-0000-0000-0000-0000000000b1',
  'reminded_1h → customer with address');
select is(pg_temp.ev('completed'), null, 'completed → no notification');
select is(pg_temp.ev('no_show', 'merchant'), null, 'no_show → no notification');

update public.shops set address = null;
select is(pg_temp.ev('reminded_1h'),
  'customer|reminder_1h|預約即將開始|14:00 阿哲理髮 剪髮|/bookings/00000000-0000-0000-0000-0000000000b1',
  'reminded_1h without address omits it');
update public.profiles set display_name = '' where id = '00000000-0000-0000-0000-0000000000c1';
select is(pg_temp.ev('expiring_soon'),
  'owner|booking_expiring_soon|預約即將逾時|客人 的預約將在 1 小時後失效，請盡快確認|/merchant/bookings/00000000-0000-0000-0000-0000000000b1',
  'empty display name shows 客人');

-- ── 與 RPC 串接 ──────────────────────────────────────────────
delete from public.notifications;
select public._confirm_booking('00000000-0000-0000-0000-0000000000b1',
                               '00000000-0000-0000-0000-0000000000a1', '2026-11-12 09:00+08');
select is((select type from public.notifications where user_id = '00000000-0000-0000-0000-0000000000c1'),
  'booking_confirmed', 'confirm_booking produces a notification for the customer');

-- 內部函式不開放
select ok(not has_function_privilege('authenticated', 'public.render_notification(public.booking_events)', 'execute'),
  'render_notification is not callable by app users');

select * from finish();
rollback;
