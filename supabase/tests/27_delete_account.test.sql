-- M8.4 刪除帳號的資料處理（docs/06 §7、docs/04 T11）
-- 現在 11/20 12:00（台北）
begin;
create extension if not exists pgtap with schema extensions;
truncate public.profiles cascade;
select plan(24);

-- o = 老闆（要刪除）、c = 客人（要刪除）、x = 其他客人、o2 = 其他店老闆
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'owner@test.dev'),
  ('00000000-0000-0000-0000-0000000000a2', 'owner2@test.dev'),
  ('00000000-0000-0000-0000-0000000000c1', 'c@test.dev'),
  ('00000000-0000-0000-0000-0000000000c2', 'x@test.dev');
update public.profiles set display_name = '王小明', phone = '0912', avatar_path = '00000000-0000-0000-0000-0000000000c1/a.png'
 where id = '00000000-0000-0000-0000-0000000000c1';
update public.profiles set display_name = '阿哲' where id = '00000000-0000-0000-0000-0000000000a1';
update public.profiles set display_name = '小華' where id = '00000000-0000-0000-0000-0000000000c2';
insert into public.shops (id, owner_id, name, is_published) values
  ('00000000-0000-0000-0000-00000000aa01', '00000000-0000-0000-0000-0000000000a1', '阿哲理髮', true),
  ('00000000-0000-0000-0000-00000000aa02', '00000000-0000-0000-0000-0000000000a2', 'B 店', true);
insert into public.services (id, shop_id, name, duration_minutes) values
  ('00000000-0000-0000-0000-0000000005c1', '00000000-0000-0000-0000-00000000aa01', '剪髮', 30),
  ('00000000-0000-0000-0000-0000000005c2', '00000000-0000-0000-0000-00000000aa02', '剪髮', 30);
insert into public.devices (user_id, fcm_token, platform) values
  ('00000000-0000-0000-0000-0000000000c1', 'token-c', 'android'),
  ('00000000-0000-0000-0000-0000000000c2', 'token-x', 'android');

create temp table t (name text primary key, id uuid);
create function pg_temp.mk(
  p_name text, p_starts timestamptz, p_status public.booking_status default 'confirmed',
  p_customer uuid default '00000000-0000-0000-0000-0000000000c1',
  p_shop uuid default '00000000-0000-0000-0000-00000000aa02'
) returns void language sql as $$
  with b as (
    insert into public.bookings (shop_id, customer_id, service_id, service_name, duration_minutes, buffer_minutes,
                                 starts_at, ends_at, blocked_until, status, expires_at)
    values (p_shop, p_customer,
            case when p_shop = '00000000-0000-0000-0000-00000000aa01'
                 then '00000000-0000-0000-0000-0000000005c1'::uuid
                 else '00000000-0000-0000-0000-0000000005c2'::uuid end,
            '剪髮', 30, 0, p_starts, p_starts + interval '30 minutes', p_starts + interval '30 minutes',
            p_status, '2026-11-20 20:00+08')
    returning id
  )
  insert into t select p_name, id from b
$$;
create function pg_temp.id(p_name text) returns uuid language sql as $$ select id from t where name = p_name $$;
create function pg_temp.status(p_name text) returns text language sql as $$
  select status::text from public.bookings where id = pg_temp.id(p_name)
$$;

-- 客人 c 的預約（在 B 店）
select pg_temp.mk('c_confirmed', '2026-11-21 10:00+08');
select pg_temp.mk('c_pending',   '2026-11-22 10:00+08', 'pending');
select pg_temp.mk('c_started',   '2026-11-20 11:30+08');                 -- 已開始：不取消
select pg_temp.mk('c_done',      '2026-11-19 10:00+08', 'completed');
-- 老闆 o 的店（阿哲理髮）的預約
select pg_temp.mk('o_confirmed', '2026-11-21 11:00+08', p_customer => '00000000-0000-0000-0000-0000000000c2',
                  p_shop => '00000000-0000-0000-0000-00000000aa01');
-- 與兩者無關
select pg_temp.mk('other',       '2026-11-21 12:00+08', p_customer => '00000000-0000-0000-0000-0000000000c2');

-- ── 權限：只有 service_role 能執行 ────────────────────────────
select ok(not has_function_privilege('authenticated', 'public._delete_account(uuid, timestamptz)', 'execute'),
          'authenticated cannot call _delete_account');
select ok(not has_function_privilege('anon', 'public._delete_account(uuid, timestamptz)', 'execute'),
          'anon cannot call _delete_account');
select ok(has_function_privilege('service_role', 'public._delete_account(uuid, timestamptz)', 'execute'),
          'service_role can call _delete_account');

-- ── 刪除客人 c ──────────────────────────────────────────────
create temp table r as
  select public._delete_account('00000000-0000-0000-0000-0000000000c1', '2026-11-20 12:00+08') as ids;

select is((select cardinality(ids) from r), 2, 'returns the two cancelled booking ids');
select is(pg_temp.status('c_confirmed'), 'cancelled', 'future confirmed booking cancelled');
select is(pg_temp.status('c_pending'), 'cancelled', 'future pending booking cancelled');
select is(pg_temp.status('c_started'), 'confirmed', 'booking already started is kept');
select is(pg_temp.status('c_done'), 'completed', 'past booking is kept');
select is(pg_temp.status('other'), 'confirmed', 'unrelated booking untouched');
select is((select cancelled_by::text from public.bookings where id = pg_temp.id('c_confirmed')), 'system',
          'cancelled_by is system');
select is((select count(*)::int from public.booking_events
            where booking_id = pg_temp.id('c_confirmed') and event = 'cancelled' and actor = 'system'),
          1, 'system cancelled event written');
select is((select count(*)::int from public.notifications
            where user_id = '00000000-0000-0000-0000-0000000000a2' and type = 'booking_cancelled'),
          2, 'shop owner notified for each cancelled booking');
select is((select body from public.messages
            where booking_id = pg_temp.id('c_confirmed') and kind = 'system'
            order by id desc limit 1),
          '對方帳號已刪除，預約已取消', 'system message tells the other side');

select is((select display_name from public.profiles where id = '00000000-0000-0000-0000-0000000000c1'),
          '已刪除的使用者', 'profile anonymised');
select ok((select phone is null and avatar_path is null and deleted_at = '2026-11-20 12:00+08'
             from public.profiles where id = '00000000-0000-0000-0000-0000000000c1'),
          'phone and avatar cleared, deleted_at set');
select is((select count(*)::int from public.devices where user_id = '00000000-0000-0000-0000-0000000000c1'),
          0, 'devices deleted');
select is((select count(*)::int from public.notifications where user_id = '00000000-0000-0000-0000-0000000000c1'),
          0, 'own notifications deleted');
select is((select count(*)::int from public.devices where user_id = '00000000-0000-0000-0000-0000000000c2'),
          1, 'other users devices untouched');

-- 再呼叫一次：不出錯、deleted_at 不變
select is(public._delete_account('00000000-0000-0000-0000-0000000000c1', '2026-11-20 13:00+08'),
          '{}'::uuid[], 'calling again cancels nothing');
select is((select deleted_at from public.profiles where id = '00000000-0000-0000-0000-0000000000c1'),
          '2026-11-20 12:00+08'::timestamptz, 'deleted_at keeps the first time');

-- ── 刪除老闆 o：店家的預約取消、店家停止公開 ──────────────────
select is(public._delete_account('00000000-0000-0000-0000-0000000000a1', '2026-11-20 12:00+08'),
          array[pg_temp.id('o_confirmed')], 'shop owner: shop bookings cancelled');
select is((select is_published from public.shops where id = '00000000-0000-0000-0000-00000000aa01'),
          false, 'shop unpublished');
select is((select count(*)::int from public.notifications
            where user_id = '00000000-0000-0000-0000-0000000000c2' and type = 'booking_cancelled'),
          1, 'customer of the deleted shop notified');

-- ── 錯誤 ──────────────────────────────────────────────────
select throws_ok($$ select public._delete_account('00000000-0000-0000-0000-0000000000ff', now()) $$,
                 'P0001', 'NOT_FOUND', 'unknown user is NOT_FOUND');

select * from finish();
rollback;
