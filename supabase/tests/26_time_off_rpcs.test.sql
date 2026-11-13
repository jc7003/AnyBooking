-- M7.5 請假（docs/06 §4、docs/08 §2、docs/04 T10）
-- 現在 11/12 09:00（台北）；請假 11/13 12:00–15:00
begin;
create extension if not exists pgtap with schema extensions;
truncate public.profiles cascade;
select plan(29);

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

-- o = 老闆、o2 = 另一家店老闆、x / y = 客人、n = 沒有店的人
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'owner@test.dev'),
  ('00000000-0000-0000-0000-0000000000a2', 'owner2@test.dev'),
  ('00000000-0000-0000-0000-0000000000c1', 'x@test.dev'),
  ('00000000-0000-0000-0000-0000000000c2', 'y@test.dev');
update public.profiles set display_name = '王小明' where id = '00000000-0000-0000-0000-0000000000c1';
insert into public.shops (id, owner_id, name, is_published) values
  ('00000000-0000-0000-0000-00000000aa01', '00000000-0000-0000-0000-0000000000a1', '阿哲理髮', true),
  ('00000000-0000-0000-0000-00000000aa02', '00000000-0000-0000-0000-0000000000a2', 'B 店', true);
insert into public.services (id, shop_id, name, duration_minutes) values
  ('00000000-0000-0000-0000-0000000005c1', '00000000-0000-0000-0000-00000000aa01', '剪髮', 30),
  ('00000000-0000-0000-0000-0000000005c2', '00000000-0000-0000-0000-00000000aa02', '剪髮', 30);

create temp table t (name text primary key, id uuid);
create function pg_temp.mk(
  p_name text, p_starts timestamptz, p_status public.booking_status default 'confirmed',
  p_customer uuid default '00000000-0000-0000-0000-0000000000c1',
  p_shop uuid default '00000000-0000-0000-0000-00000000aa01',
  p_buffer int default 0
) returns void language sql as $$
  with b as (
    insert into public.bookings (shop_id, customer_id, service_id, service_name, duration_minutes, buffer_minutes,
                                 starts_at, ends_at, blocked_until, status, expires_at)
    values (p_shop, p_customer,
            case when p_shop = '00000000-0000-0000-0000-00000000aa01'
                 then '00000000-0000-0000-0000-0000000005c1'::uuid
                 else '00000000-0000-0000-0000-0000000005c2'::uuid end,
            '剪髮', 30, p_buffer,
            p_starts, p_starts + interval '30 minutes', p_starts + make_interval(mins => 30 + p_buffer),
            p_status, '2026-11-12 21:00+08')
    returning id
  )
  insert into t select p_name, id from b
$$;
create function pg_temp.id(p_name text) returns uuid language sql as $$ select id from t where name = p_name $$;
create function pg_temp.status(p_name text) returns text language sql as $$
  select status::text from public.bookings where id = pg_temp.id(p_name)
$$;

select pg_temp.mk('confirmed', '2026-11-13 12:30+08');
select pg_temp.mk('pending',   '2026-11-13 14:30+08', 'pending', '00000000-0000-0000-0000-0000000000c2');
select pg_temp.mk('before',    '2026-11-13 11:30+08', p_buffer => 30);   -- 只有緩衝與請假重疊
select pg_temp.mk('after',     '2026-11-13 15:00+08');                   -- 剛好在請假結束時開始
select pg_temp.mk('cancelled', '2026-11-13 13:00+08', 'cancelled');
select pg_temp.mk('other',     '2026-11-13 13:00+08', p_customer => '00000000-0000-0000-0000-0000000000c2',
                  p_shop => '00000000-0000-0000-0000-00000000aa02');

create function pg_temp.preview(
  p_caller uuid default '00000000-0000-0000-0000-0000000000a1',
  p_starts timestamptz default '2026-11-13 12:00+08', p_ends timestamptz default '2026-11-13 15:00+08',
  p_now timestamptz default '2026-11-12 09:00+08'
) returns text language plpgsql as $$
begin
  return public._preview_time_off(p_starts, p_ends, p_caller, p_now)::text;
exception when others then
  return sqlerrm;
end $$;
create function pg_temp.create(
  p_message text, p_reason text default '家中有事',
  p_starts timestamptz default '2026-11-13 12:00+08', p_ends timestamptz default '2026-11-13 15:00+08',
  p_now timestamptz default '2026-11-12 09:00+08'
) returns text language plpgsql as $$
begin
  return public._create_time_off(p_starts, p_ends, p_reason, p_message,
                                 '00000000-0000-0000-0000-0000000000a1', p_now)::text;
exception when others then
  return sqlerrm;
end $$;

-- ── preview_time_off ────────────────────────────────────────
select is(
  (select array_agg(e ->> 'id' order by e ->> 'starts_at')
     from jsonb_array_elements(public._preview_time_off('2026-11-13 12:00+08', '2026-11-13 15:00+08',
                                 '00000000-0000-0000-0000-0000000000a1', '2026-11-12 09:00+08')) e),
  array[pg_temp.id('confirmed')::text, pg_temp.id('pending')::text],
  'preview: pending and confirmed bookings overlapping the service time');
select is(
  ((public._preview_time_off('2026-11-13 12:00+08', '2026-11-13 15:00+08',
     '00000000-0000-0000-0000-0000000000a1', '2026-11-12 09:00+08')) -> 0) - 'id' - 'customer_id',
  jsonb_build_object('customer_name', '王小明', 'service_name', '剪髮',
                     'starts_at', '2026-11-13T04:30:00+00:00', 'ends_at', '2026-11-13T05:00:00+00:00',
                     'status', 'confirmed'),
  'preview: each row has customer name, service, time and status');
select is(pg_temp.preview(p_starts => '2026-11-14 12:00+08', p_ends => '2026-11-14 15:00+08'), '[]',
  'preview: no affected bookings → empty array');
select is(
  (select array_agg(e ->> 'id')
     from jsonb_array_elements(public._preview_time_off('2026-11-13 12:40+08', '2026-11-13 15:00+08',
                                 '00000000-0000-0000-0000-0000000000a1', '2026-11-13 12:40+08')) e),
  array[pg_temp.id('pending')::text],
  'preview: bookings already started are not affected');
select is(pg_temp.preview('00000000-0000-0000-0000-0000000000c1'), 'NOT_ALLOWED', 'preview: caller without a shop → NOT_ALLOWED');
select is(pg_temp.preview(p_ends => '2026-11-13 12:00+08'), 'INVALID_INPUT', 'preview: ends_at must be after starts_at');
select is(pg_temp.preview(p_starts => '2026-11-12 08:54+08'), 'INVALID_INPUT', 'preview: more than 5 minutes in the past → INVALID_INPUT');
select is(pg_temp.preview(p_starts => '2026-11-12 08:56+08', p_ends => '2026-11-12 10:00+08'), '[]',
  'preview: within 5 minutes of now is allowed');
select is((select count(*)::int from public.booking_events), 0, 'preview writes nothing');

-- ── create_time_off：驗證 ───────────────────────────────────
select is(pg_temp.create(null), 'REASON_REQUIRED', 'create: affected bookings need a message');
select is(pg_temp.create('   '), 'REASON_REQUIRED', 'create: blank message counts as missing');
select is(pg_temp.create(repeat('字', 1001)), 'INVALID_INPUT', 'create: message over 1000 chars → INVALID_INPUT');
select is(pg_temp.status('confirmed'), 'confirmed', 'create: failed call changes nothing');
select is((select count(*)::int from public.time_off), 0, 'create: failed call creates no time off');

-- ── create_time_off：成功 ───────────────────────────────────
select is(
  (pg_temp.create('  很抱歉，店家當天臨時休息。  ')::jsonb -> 'cancelled_booking_ids'),
  jsonb_build_array(pg_temp.id('confirmed'), pg_temp.id('pending')),
  'create: returns the cancelled booking ids');
select is(
  (select format('%s|%s|%s|%s', status, cancelled_by, cancel_reason, closed_at)
     from public.bookings where id = pg_temp.id('confirmed')),
  'cancelled|merchant|很抱歉，店家當天臨時休息。|2026-11-12 01:00:00+00',
  'create: affected bookings cancelled by the merchant with the message');
select is(pg_temp.status('pending'), 'cancelled', 'create: pending bookings are cancelled too');
select is(array[pg_temp.status('before'), pg_temp.status('after'), pg_temp.status('other')],
  array['confirmed', 'confirmed', 'confirmed'], 'create: buffer-only, adjacent and other-shop bookings are untouched');
select is(
  (select format('%s|%s|%s|%s', actor, from_status, to_status, payload)
     from public.booking_events where booking_id = pg_temp.id('confirmed')),
  'merchant|confirmed|cancelled|{"reason": "很抱歉，店家當天臨時休息。", "source": "time_off"}',
  'create: cancelled event with source time_off');
select is(
  (select array_agg(type order by user_id) from public.notifications),
  array['booking_cancelled_time_off', 'booking_cancelled_time_off'],
  'create: each customer gets booking_cancelled_time_off');
select is(
  (select array_agg(body) from public.messages where kind = 'system' and booking_id = pg_temp.id('confirmed')),
  array['很抱歉，店家當天臨時休息。'],
  'create: the message appears as a system message in the conversation');
select is(
  (select format('%s|%s|%s', starts_at, ends_at, reason) from public.time_off),
  '2026-11-13 04:00:00+00|2026-11-13 07:00:00+00|家中有事', 'create: time off stored with the private reason');

-- 沒有受影響的預約：不需要訊息
select ok((pg_temp.create(null, null, '2026-11-20 00:00+08', '2026-11-21 00:00+08')::jsonb ->> 'time_off_id') is not null,
  'create: without affected bookings no message is needed');
select is((select reason from public.time_off where starts_at = '2026-11-20 00:00+08'), null,
  'create: private reason is optional');

-- ── 公開函式 ────────────────────────────────────────────────
select throws_ok($$ select public.preview_time_off(now() + interval '1 day', now() + interval '2 days') $$,
  'P0001', 'NOT_AUTHENTICATED', 'preview_time_off requires login');
select throws_ok($$ select public.create_time_off(now() + interval '1 day', now() + interval '2 days') $$,
  'P0001', 'NOT_AUTHENTICATED', 'create_time_off requires login');
select pg_temp.login('00000000-0000-0000-0000-0000000000a1');
select is(public.preview_time_off(now() + interval '30 days', now() + interval '31 days'), '[]'::jsonb,
  'preview_time_off works for the owner');
select ok((public.create_time_off(now() + interval '30 days', now() + interval '31 days') ->> 'time_off_id') is not null,
  'create_time_off works for the owner');
select throws_ok($$ select public._create_time_off(now(), now() + interval '1 hour', null, null, auth.uid(), now()) $$,
  '42501', null, 'internal functions are not callable by app users');
select pg_temp.logout();

select * from finish();
rollback;
