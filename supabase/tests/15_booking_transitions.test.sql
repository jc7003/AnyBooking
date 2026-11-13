-- M4.5 預約狀態轉換（docs/04 §2 T2、T3、T5、T6、T7、T9；docs/06 §3）
-- 預約：2026-11-13 10:00–10:30（台北），expires_at 11/12 21:00；現在 11/12 09:00
begin;
create extension if not exists pgtap with schema extensions;
truncate public.profiles cascade;
select plan(43);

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

-- o = 店家老闆、x = 預約的客人、y = 無關的人
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'owner@test.dev'),
  ('00000000-0000-0000-0000-0000000000c1', 'x@test.dev'),
  ('00000000-0000-0000-0000-0000000000c2', 'y@test.dev');
insert into public.shops (id, owner_id, name, is_published) values
  ('00000000-0000-0000-0000-00000000aa01', '00000000-0000-0000-0000-0000000000a1', 'A 店', true);
insert into public.services (id, shop_id, name, duration_minutes) values
  ('00000000-0000-0000-0000-0000000005c1', '00000000-0000-0000-0000-00000000aa01', '剪髮', 30);
insert into public.business_hours (shop_id, weekday, open_time, close_time) values
  ('00000000-0000-0000-0000-00000000aa01', 5, '10:00', '12:00');

-- 清掉既有預約，建立一筆指定狀態的預約，回傳 id
create function pg_temp.booking(
  p_status public.booking_status default 'pending',
  p_expires timestamptz default '2026-11-12 21:00+08'
) returns uuid language sql as $$
  delete from public.messages where booking_id in (select id from public.bookings); delete from public.bookings;
  insert into public.bookings (shop_id, customer_id, service_id, service_name, duration_minutes, buffer_minutes,
                               starts_at, ends_at, blocked_until, status, expires_at)
  values ('00000000-0000-0000-0000-00000000aa01', '00000000-0000-0000-0000-0000000000c1',
          '00000000-0000-0000-0000-0000000005c1', '剪髮', 30, 10,
          '2026-11-13 10:00+08', '2026-11-13 10:30+08', '2026-11-13 11:00+08', p_status, p_expires)
  returning id
$$;

-- 執行轉換，成功回傳 'OK'，失敗回傳錯誤碼（失敗時資料不變）
create function pg_temp.run(
  p_op text, p_id uuid, p_caller uuid,
  p_at timestamptz default '2026-11-12 09:00+08', p_reason text default null
) returns text language plpgsql as $$
begin
  execute case p_op
    when 'confirm' then format('select public._confirm_booking(%L, %L, %L)', p_id, p_caller, p_at)
    when 'reject'  then format('select public._reject_booking(%L, %L, %L, %L)', p_id, p_reason, p_caller, p_at)
    when 'cancel'  then format('select public._cancel_booking(%L, %L, %L, %L)', p_id, p_reason, p_caller, p_at)
    when 'no_show' then format('select public._mark_no_show(%L, %L, %L)', p_id, p_caller, p_at)
  end;
  return 'OK';
exception when others then
  return sqlerrm;
end $$;

-- 對多個起始狀態執行同一個操作，回傳出現過的結果（去重）
create function pg_temp.run_each(
  p_statuses text[], p_op text, p_caller uuid,
  p_at timestamptz default '2026-11-12 09:00+08', p_reason text default null
) returns text[] language sql as $$
  select array_agg(distinct pg_temp.run(p_op, pg_temp.booking(s::public.booking_status), p_caller, p_at, p_reason))
    from unnest(p_statuses) s
$$;

create function pg_temp.current() returns public.bookings language sql as $$
  select * from public.bookings limit 1
$$;
create function pg_temp.last_event() returns text language sql as $$
  select format('%s %s %s %s→%s %s', event, actor, actor_id, coalesce(from_status::text, '-'), to_status, payload)
    from public.booking_events order by id desc limit 1
$$;

-- ── T2 confirm_booking ──────────────────────────────────────
select pg_temp.booking();
select is(pg_temp.run('confirm', (pg_temp.current()).id, '00000000-0000-0000-0000-0000000000a1'), 'OK',
  'T2 merchant confirms a pending booking');
select is(((pg_temp.current()).status::text, (pg_temp.current()).confirmed_at)::text,
  ('confirmed', '2026-11-12 09:00+08'::timestamptz)::text, 'T2 status confirmed, confirmed_at = now');
select is(pg_temp.last_event(),
  'confirmed merchant 00000000-0000-0000-0000-0000000000a1 pending→confirmed {}', 'T2 event recorded');

select is(pg_temp.run('confirm', pg_temp.booking(), '00000000-0000-0000-0000-0000000000a1', '2026-11-12 21:00+08'),
  'INVALID_STATE', 'T2 cannot confirm at expires_at');
select is(pg_temp.run_each(array['confirmed','rejected','expired','cancelled','completed','no_show'],
                           'confirm', '00000000-0000-0000-0000-0000000000a1'),
  array['INVALID_STATE'], 'T2 only pending can be confirmed');
select is(pg_temp.run('confirm', pg_temp.booking(), '00000000-0000-0000-0000-0000000000c1'),
  'NOT_ALLOWED', 'T2 customer cannot confirm');
select is(pg_temp.run('confirm', pg_temp.booking(), '00000000-0000-0000-0000-0000000000c2'),
  'NOT_FOUND', 'unrelated user gets NOT_FOUND');
select is(pg_temp.run('confirm', gen_random_uuid(), '00000000-0000-0000-0000-0000000000a1'),
  'NOT_FOUND', 'unknown booking gets NOT_FOUND');
select is((pg_temp.current()).status::text, 'pending', 'failed transitions leave the booking unchanged');

-- ── T3 reject_booking ───────────────────────────────────────
select pg_temp.booking();
select is(pg_temp.run('reject', (pg_temp.current()).id, '00000000-0000-0000-0000-0000000000a1', p_reason => '  當天沒空  '),
  'OK', 'T3 merchant rejects a pending booking');
select is(((pg_temp.current()).status::text, (pg_temp.current()).cancelled_by::text,
           (pg_temp.current()).cancel_reason, (pg_temp.current()).closed_at)::text,
  ('rejected', 'merchant', '當天沒空', '2026-11-12 09:00+08'::timestamptz)::text,
  'T3 status, cancelled_by, trimmed reason and closed_at');
select is(pg_temp.last_event(),
  'rejected merchant 00000000-0000-0000-0000-0000000000a1 pending→rejected {"reason": "當天沒空"}',
  'T3 event records the reason');

select is(pg_temp.run('reject', pg_temp.booking(), '00000000-0000-0000-0000-0000000000a1', p_reason => '   '),
  'OK', 'T3 reason is optional');
select is(((pg_temp.current()).cancel_reason, pg_temp.last_event() like '%{}')::text, '(,t)',
  'T3 blank reason is stored as null');

select is(pg_temp.run('reject', pg_temp.booking(), '00000000-0000-0000-0000-0000000000a1', '2026-11-12 21:00+08'),
  'INVALID_STATE', 'T3 cannot reject at expires_at');
select is(pg_temp.run_each(array['confirmed','rejected','expired','cancelled','completed','no_show'],
                           'reject', '00000000-0000-0000-0000-0000000000a1'),
  array['INVALID_STATE'], 'T3 only pending can be rejected');
select is(pg_temp.run('reject', pg_temp.booking(), '00000000-0000-0000-0000-0000000000c1'),
  'NOT_ALLOWED', 'T3 customer cannot reject');

-- ── T5、T6 客人取消 ─────────────────────────────────────────
select pg_temp.booking('pending');
select is(pg_temp.run('cancel', (pg_temp.current()).id, '00000000-0000-0000-0000-0000000000c1'), 'OK',
  'T5 customer withdraws a pending booking without a reason');
select is(((pg_temp.current()).status::text, (pg_temp.current()).cancelled_by::text,
           (pg_temp.current()).cancel_reason, (pg_temp.current()).closed_at)::text,
  ('cancelled', 'customer', null, '2026-11-12 09:00+08'::timestamptz)::text, 'T5 cancelled by customer');
select ok('10:00' = any(
  select to_char((e->>'starts_at')::timestamptz at time zone 'Asia/Taipei', 'HH24:MI')
    from jsonb_array_elements(public._available_slots('00000000-0000-0000-0000-00000000aa01',
      '00000000-0000-0000-0000-0000000005c1', '2026-11-13', '00000000-0000-0000-0000-0000000000c2',
      '2026-11-12 09:00+08')->'slots') e),
  'T5 the cancelled slot is bookable again');

select pg_temp.booking('confirmed');
select is(pg_temp.run('cancel', (pg_temp.current()).id, '00000000-0000-0000-0000-0000000000c1',
                      '2026-11-13 09:59:59+08', '有事'), 'OK',
  'T6 customer cancels a confirmed booking just before it starts');
select is(pg_temp.last_event(),
  'cancelled customer 00000000-0000-0000-0000-0000000000c1 confirmed→cancelled {"reason": "有事"}',
  'T6 event records from_status and reason');

select is(pg_temp.run('cancel', pg_temp.booking('confirmed'), '00000000-0000-0000-0000-0000000000c1',
                      '2026-11-13 10:00+08'),
  'INVALID_STATE', 'T6 customer cannot cancel once it has started');
select is(pg_temp.run_each(array['rejected','expired','cancelled','completed','no_show'],
                           'cancel', '00000000-0000-0000-0000-0000000000c1'),
  array['INVALID_STATE'], 'T5/T6 customer cannot cancel a closed booking');

-- ── T7 店家取消 ─────────────────────────────────────────────
select pg_temp.booking('confirmed');
select is(pg_temp.run('cancel', (pg_temp.current()).id, '00000000-0000-0000-0000-0000000000a1', p_reason => '設備故障'),
  'OK', 'T7 merchant cancels a confirmed booking with a reason');
select is(((pg_temp.current()).status::text, (pg_temp.current()).cancelled_by::text,
           (pg_temp.current()).cancel_reason)::text,
  ('cancelled', 'merchant', '設備故障')::text, 'T7 cancelled by merchant with reason');

select is(pg_temp.run('cancel', pg_temp.booking('confirmed'), '00000000-0000-0000-0000-0000000000a1'),
  'REASON_REQUIRED', 'T7 merchant must give a reason');
select is(pg_temp.run('cancel', pg_temp.booking('confirmed'), '00000000-0000-0000-0000-0000000000a1', p_reason => '  '),
  'REASON_REQUIRED', 'T7 blank reason counts as missing');
select is(pg_temp.run('cancel', pg_temp.booking('pending'), '00000000-0000-0000-0000-0000000000a1', p_reason => '不行'),
  'INVALID_STATE', 'T7 merchant cannot cancel pending (use reject_booking)');
select is(pg_temp.run('cancel', pg_temp.booking('confirmed'), '00000000-0000-0000-0000-0000000000a1',
                      '2026-11-13 10:00+08', '來不及'),
  'INVALID_STATE', 'T7 merchant cannot cancel once it has started');
select is(pg_temp.run('cancel', pg_temp.booking('confirmed'), '00000000-0000-0000-0000-0000000000c2', p_reason => 'x'),
  'NOT_FOUND', 'unrelated user cannot cancel');

-- ── T9 mark_no_show ─────────────────────────────────────────
select pg_temp.booking('confirmed');
select is(pg_temp.run('no_show', (pg_temp.current()).id, '00000000-0000-0000-0000-0000000000a1', '2026-11-13 10:00+08'),
  'OK', 'T9 confirmed can be marked from starts_at');
select is(((pg_temp.current()).status::text, (pg_temp.current()).closed_at)::text,
  ('no_show', '2026-11-13 10:00+08'::timestamptz)::text, 'T9 status no_show and closed_at');

select pg_temp.booking('completed');
select is(pg_temp.run('no_show', (pg_temp.current()).id, '00000000-0000-0000-0000-0000000000a1',
                      '2026-11-15 10:29:59+08'),
  'OK', 'T9 completed can be marked until ends_at + 48h');
select is(pg_temp.last_event(),
  'no_show merchant 00000000-0000-0000-0000-0000000000a1 completed→no_show {}', 'T9 event records from_status');

select is(pg_temp.run('no_show', pg_temp.booking('confirmed'), '00000000-0000-0000-0000-0000000000a1',
                      '2026-11-13 09:59:59+08'),
  'INVALID_STATE', 'T9 not before starts_at');
select is(pg_temp.run('no_show', pg_temp.booking('completed'), '00000000-0000-0000-0000-0000000000a1',
                      '2026-11-15 10:30+08'),
  'INVALID_STATE', 'T9 not at ends_at + 48h');
select is(pg_temp.run_each(array['pending','rejected','expired','cancelled','no_show'],
                           'no_show', '00000000-0000-0000-0000-0000000000a1', '2026-11-13 10:00+08'),
  array['INVALID_STATE'], 'T9 only confirmed or completed');
select is(pg_temp.run('no_show', pg_temp.booking('confirmed'), '00000000-0000-0000-0000-0000000000c1',
                      '2026-11-13 10:00+08'),
  'NOT_ALLOWED', 'T9 customer cannot mark no-show');

-- ── 公開 RPC 與權限 ─────────────────────────────────────────
create function pg_temp.err(p_sql text) returns text language plpgsql as $$
begin
  execute p_sql;
  return 'OK';
exception when others then
  return sqlerrm;
end $$;

-- expires_at 用真實時間，讓公開 RPC（使用 now()）可以確認
select pg_temp.booking('pending', now() + interval '1 hour');
select is(
  array[pg_temp.err(format('select public.confirm_booking(%L)', (pg_temp.current()).id)),
        pg_temp.err(format('select public.reject_booking(%L)', (pg_temp.current()).id)),
        pg_temp.err(format('select public.cancel_booking(%L)', (pg_temp.current()).id)),
        pg_temp.err(format('select public.mark_no_show(%L)', (pg_temp.current()).id))],
  array_fill('NOT_AUTHENTICATED'::text, array[4]), 'public rpcs require login');

select pg_temp.login('00000000-0000-0000-0000-0000000000c1');
select is(pg_temp.err(format('select public.reject_booking(%L)', (pg_temp.current()).id)),
  'NOT_ALLOWED', 'public rpc uses auth.uid(): customer cannot reject');
select pg_temp.logout();

select pg_temp.login('00000000-0000-0000-0000-0000000000a1');
select is((public.confirm_booking((pg_temp.current()).id)).status::text, 'confirmed',
  'public rpc uses auth.uid(): owner confirms');
select throws_ok(
  format('select public._confirm_booking(%L, %L, now())', gen_random_uuid(), '00000000-0000-0000-0000-0000000000a1'),
  '42501', null, 'internal versions are not callable from the app');
select pg_temp.logout();

select * from finish();
rollback;
