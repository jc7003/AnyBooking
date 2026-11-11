-- M2.5 bookings、booking_events
begin;
create extension if not exists pgtap with schema extensions;
-- 清空 seed.sql 的資料，讓測試從空的狀態開始（交易結束會 rollback，seed 不受影響）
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
-- 以管理者身分建立預約（模擬 RPC）
create function pg_temp.book(p_customer uuid, p_start timestamptz, p_minutes int, p_buffer_end timestamptz,
                             p_status public.booking_status default 'pending', p_shop uuid default '00000000-0000-0000-0000-00000000d0d0')
returns uuid language sql as $$
  insert into public.bookings (shop_id, customer_id, service_name, duration_minutes, buffer_minutes,
                               starts_at, ends_at, blocked_until, status)
  values (p_shop, p_customer, '剪髮', p_minutes, 10, p_start, p_start + make_interval(mins => p_minutes),
          p_buffer_end, p_status)
  returning id;
$$;

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000d1', 'owner@test.dev'),
  ('00000000-0000-0000-0000-0000000000d2', 'customer-a@test.dev'),
  ('00000000-0000-0000-0000-0000000000d3', 'customer-b@test.dev'),
  ('00000000-0000-0000-0000-0000000000d4', 'owner2@test.dev');
insert into public.shops (id, owner_id, name, is_published) values
  ('00000000-0000-0000-0000-00000000d0d0', '00000000-0000-0000-0000-0000000000d1', 'Shop', true),
  ('00000000-0000-0000-0000-00000000d0d1', '00000000-0000-0000-0000-0000000000d4', 'Shop 2', true);

-- ── 防重複預約（exclusion constraint）─────────────────────────
-- A：10:00–10:30，緩衝後佔用到 11:00
select lives_ok(
  $$select pg_temp.book('00000000-0000-0000-0000-0000000000d2', '2030-01-07 10:00+08', 30, '2030-01-07 11:00+08')$$,
  'first booking is created');
select throws_ok(
  $$select pg_temp.book('00000000-0000-0000-0000-0000000000d3', '2030-01-07 10:30+08', 30, '2030-01-07 11:00+08')$$,
  '23P01', null, 'overlapping pending booking is rejected');
select throws_ok(
  $$select pg_temp.book('00000000-0000-0000-0000-0000000000d3', '2030-01-07 09:30+08', 60, '2030-01-07 11:00+08', 'confirmed')$$,
  '23P01', null, 'overlapping confirmed booking is rejected');
select lives_ok(
  $$select pg_temp.book('00000000-0000-0000-0000-0000000000d3', '2030-01-07 11:00+08', 30, '2030-01-07 12:00+08')$$,
  'booking starting exactly at blocked_until is allowed ([start, end))');
select lives_ok(
  $$select pg_temp.book('00000000-0000-0000-0000-0000000000d3', '2030-01-07 10:00+08', 30, '2030-01-07 11:00+08',
                        'pending', '00000000-0000-0000-0000-00000000d0d1')$$,
  'same time at another shop is allowed');

-- 取消後時段釋出
update public.bookings set status = 'cancelled'
  where customer_id = '00000000-0000-0000-0000-0000000000d2';
select lives_ok(
  $$select pg_temp.book('00000000-0000-0000-0000-0000000000d3', '2030-01-07 10:00+08', 30, '2030-01-07 11:00+08')$$,
  'cancelled booking no longer blocks the slot');
select lives_ok(
  $$select pg_temp.book('00000000-0000-0000-0000-0000000000d2', '2030-01-07 10:00+08', 30, '2030-01-07 11:00+08', 'expired')$$,
  'inactive (expired) bookings may overlap');

-- ── 其他約束 ────────────────────────────────────────────────
select throws_ok(
  $$select pg_temp.book('00000000-0000-0000-0000-0000000000d2', '2030-01-08 10:15+08', 30, '2030-01-08 11:00+08')$$,
  '23514', null, 'starts_at must be on :00/:30');
select throws_ok(
  $$select pg_temp.book('00000000-0000-0000-0000-0000000000d2', '2030-01-08 10:00+08', 30, '2030-01-08 10:20+08')$$,
  '23514', null, 'blocked_until cannot be before ends_at');

-- 事件與提醒只發一次
insert into public.booking_events (booking_id, event, actor)
  select id, 'reminded_24h', 'system' from public.bookings
  where customer_id = '00000000-0000-0000-0000-0000000000d3' and status = 'pending'
    and shop_id = '00000000-0000-0000-0000-00000000d0d0' and starts_at = '2030-01-07 10:00+08';
select throws_ok(
  $$insert into public.booking_events (booking_id, event, actor)
      select id, 'reminded_24h', 'system' from public.bookings
      where customer_id = '00000000-0000-0000-0000-0000000000d3' and status = 'pending'
        and shop_id = '00000000-0000-0000-0000-00000000d0d0' and starts_at = '2030-01-07 10:00+08'$$,
  '23505', null, 'a reminder event can only be recorded once');

-- ── RLS ─────────────────────────────────────────────────────
select pg_temp.login('00000000-0000-0000-0000-0000000000d2');
select is((select count(*)::int from public.bookings), 2, 'customer A sees only own bookings');
select is((select count(*)::int from public.booking_events), 0, 'customer A cannot see events of B''s bookings');
select throws_ok(
  $$insert into public.bookings (shop_id, customer_id, service_name, duration_minutes, buffer_minutes, starts_at, ends_at, blocked_until)
    values ('00000000-0000-0000-0000-00000000d0d0', '00000000-0000-0000-0000-0000000000d2', 'x', 30, 0,
            '2030-02-01 10:00+08', '2030-02-01 10:30+08', '2030-02-01 10:30+08')$$,
  '42501', null, 'customers cannot insert bookings directly (RPC only)');
select throws_ok(
  $$update public.bookings set status = 'confirmed'$$,
  '42501', null, 'customers cannot update bookings directly (RPC only)');
select pg_temp.logout();

select pg_temp.login('00000000-0000-0000-0000-0000000000d1');
select is((select count(*)::int from public.bookings), 4, 'owner sees all bookings of own shop only');
select is((select count(*)::int from public.booking_events), 1, 'owner sees events of own shop');
select pg_temp.logout();

select * from finish();
rollback;
