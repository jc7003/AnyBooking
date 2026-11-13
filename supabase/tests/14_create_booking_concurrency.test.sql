-- M4.4 create_booking 併發（docs/05 §3 G3、docs/06 §3 步驟 3、5）
--
-- 一般測試在單一交易內執行，看不到「兩個人同時送出」的情況。
-- 這裡用 dblink 開兩條獨立連線 a、b：
--   a 開交易並建立預約（尚未 commit）→ b 送出 → 確認 b 真的在等鎖 → a commit → 看 b 的結果
-- 因為要跨連線，測試資料必須真的 commit；開頭與結尾都會清除（使用專用的 uuid）。
begin;
create extension if not exists pgtap with schema extensions;
create extension if not exists dblink with schema extensions;
select plan(8);
-- 任何一步卡住都直接失敗，不要讓整個測試掛著
set local statement_timeout = '30s';

-- 連到自己這台資料庫；loopback 是 trust 驗證，非 superuser 的 dblink 不能用，所以走容器 IP（需要密碼）
create function pg_temp.connstr() returns text language sql as $$
  select format('host=%s port=%s dbname=%s user=postgres password=postgres',
                host(inet_server_addr()), inet_server_port(), current_database())
$$;

-- s = 店家、v = 剪髮 30 分、o = 老闆、x / y = 客人
create function pg_temp.cleanup() returns text language sql as $$
  select extensions.dblink_exec(pg_temp.connstr(), $q$
    delete from public.messages where booking_id in (select id from public.bookings      where shop_id = '00000000-0000-0000-0000-0000000d5001'); delete from public.bookings      where shop_id = '00000000-0000-0000-0000-0000000d5001';
    delete from public.conversations where shop_id = '00000000-0000-0000-0000-0000000d5001';
    delete from public.shops         where id      = '00000000-0000-0000-0000-0000000d5001';
    delete from public.profiles where id in ('00000000-0000-0000-0000-0000000d0001',
                                             '00000000-0000-0000-0000-0000000d0002',
                                             '00000000-0000-0000-0000-0000000d0003');
    delete from auth.users where id in ('00000000-0000-0000-0000-0000000d0001',
                                        '00000000-0000-0000-0000-0000000d0002',
                                        '00000000-0000-0000-0000-0000000d0003');
  $q$)
$$;

select pg_temp.cleanup();
select extensions.dblink_exec(pg_temp.connstr(), $q$
  insert into auth.users (id, email) values
    ('00000000-0000-0000-0000-0000000d0001', 'concurrency-owner@test.dev'),
    ('00000000-0000-0000-0000-0000000d0002', 'concurrency-x@test.dev'),
    ('00000000-0000-0000-0000-0000000d0003', 'concurrency-y@test.dev');
  insert into public.shops (id, owner_id, name, is_published) values
    ('00000000-0000-0000-0000-0000000d5001', '00000000-0000-0000-0000-0000000d0001', '併發測試店', true);
  insert into public.services (id, shop_id, name, duration_minutes) values
    ('00000000-0000-0000-0000-0000000d5c01', '00000000-0000-0000-0000-0000000d5001', '剪髮', 30);
  insert into public.business_hours (shop_id, weekday, open_time, close_time) values
    ('00000000-0000-0000-0000-0000000d5001', 5, '10:00', '12:00');
  update public.shop_settings
     set buffer_minutes = 10, lead_time_mode = 'minutes_before', lead_time_minutes = 120,
         booking_window_months = 3, confirm_timeout_hours = 12, daily_limit_per_customer = 1
   where shop_id = '00000000-0000-0000-0000-0000000d5001';
$q$);

-- 以客人身分建立 2026-11-13（五）的預約；現在固定為 11/12 09:00
create function pg_temp.create_sql(p_customer text, p_time text) returns text language sql as $$
  select format(
    $q$select id from public._create_booking('00000000-0000-0000-0000-0000000d5001',
         '00000000-0000-0000-0000-0000000d5c01', '2026-11-13 %s+08', null, %L, '2026-11-12 09:00+08')$q$,
    p_time, p_customer)
$$;

-- 等待某連線進入「等鎖」狀態，回傳等待的鎖種類；5 秒內沒等到回傳 null
-- （連線正在執行非同步查詢時不能再對它下查詢，所以 pid 要在送出前先記下）
create temp table conn_pids (conn text primary key, pid int);
create function pg_temp.wait_for_lock(p_conn text) returns text language plpgsql as $$
declare
  v_pid  int;
  v_wait text;
begin
  select pid into v_pid from conn_pids where conn = p_conn;
  for i in 1..100 loop
    perform pg_stat_clear_snapshot();   -- pg_stat_activity 在交易中會快取，每次重新讀取
    select wait_event into v_wait
      from pg_stat_activity where pid = v_pid and wait_event_type = 'Lock';
    if found then return v_wait; end if;
    perform pg_sleep(0.05);
  end loop;
  return null;
end $$;

-- 取得非同步查詢的結果：成功回傳 'OK'，失敗回傳錯誤訊息
create function pg_temp.async_result(p_conn text) returns text language plpgsql as $$
declare
  v_msg text;
begin
  perform * from extensions.dblink_get_result(p_conn, false) as t(id uuid);
  v_msg := extensions.dblink_error_message(p_conn);
  perform * from extensions.dblink_get_result(p_conn, false) as t(id uuid);   -- 收掉結尾的空結果
  return v_msg;
end $$;

select extensions.dblink_connect('a', pg_temp.connstr());
select extensions.dblink_connect('b', pg_temp.connstr());
insert into conn_pids
select c, (select pid from extensions.dblink(c, 'select pg_backend_pid()') as t(pid int))
  from unnest(array['a', 'b']) c;

-- ── G3：兩個客人同時送出同一時段 ────────────────────────────
-- b 的 _check_slot 看不到 a 尚未 commit 的預約而通過，INSERT 時被 exclusion constraint 擋住等待；
-- a commit 後，b 得到 23P01，轉換為 SLOT_UNAVAILABLE
select extensions.dblink_exec('a', 'begin');
select is(
  (select count(*)::int from extensions.dblink('a',
     pg_temp.create_sql('00000000-0000-0000-0000-0000000d0002', '10:00')) as t(id uuid)),
  1, 'G3 customer X books 10:00 (not yet committed)');
select extensions.dblink_send_query('b', pg_temp.create_sql('00000000-0000-0000-0000-0000000d0003', '10:00'));
select is(pg_temp.wait_for_lock('b'), 'transactionid',
  'G3 customer Y waits on X''s uncommitted row (exclusion constraint)');
select extensions.dblink_exec('a', 'commit');
select matches(pg_temp.async_result('b'), 'SLOT_UNAVAILABLE',
  'G3 after X commits, Y gets SLOT_UNAVAILABLE (converted from 23P01)');
select is(
  (select count(*)::int from public.bookings
    where shop_id = '00000000-0000-0000-0000-0000000d5001' and status in ('pending', 'confirmed')),
  1, 'G3 only one booking exists');

-- ── 同一位客人同時送出兩個不同時段（每日上限 1）─────────────
-- 兩個時段不重疊，exclusion constraint 擋不住；靠 advisory lock 讓第二筆排隊，
-- 等第一筆 commit 後再檢查每日上限
select extensions.dblink_exec(pg_temp.connstr(),
  $q$delete from public.messages where booking_id in (select id from public.bookings where shop_id = '00000000-0000-0000-0000-0000000d5001'); delete from public.bookings where shop_id = '00000000-0000-0000-0000-0000000d5001'$q$);
select extensions.dblink_exec('a', 'begin');
select is(
  (select count(*)::int from extensions.dblink('a',
     pg_temp.create_sql('00000000-0000-0000-0000-0000000d0002', '10:00')) as t(id uuid)),
  1, 'customer X books 10:00 (not yet committed)');
select extensions.dblink_send_query('b', pg_temp.create_sql('00000000-0000-0000-0000-0000000d0002', '11:00'));
select is(pg_temp.wait_for_lock('b'), 'advisory',
  'X''s second request waits on the per-customer-per-day advisory lock');
select extensions.dblink_exec('a', 'commit');
select matches(pg_temp.async_result('b'), 'DAILY_LIMIT_REACHED',
  'after the first commits, the second gets DAILY_LIMIT_REACHED');
select is(
  (select count(*)::int from public.bookings
    where shop_id = '00000000-0000-0000-0000-0000000d5001'
      and customer_id = '00000000-0000-0000-0000-0000000d0002'),
  1, 'X has only one booking that day');

select extensions.dblink_disconnect('a');
select extensions.dblink_disconnect('b');
select pg_temp.cleanup();

select * from finish();
rollback;
