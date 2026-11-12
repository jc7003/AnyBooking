-- M5.2 排程函式（docs/06 §9、docs/04 §2 T4、T8、§3 其他事件）
-- 由 pg_cron 呼叫（5.3）；接受 p_now 以便測試，回傳處理筆數。
-- 以 for update skip locked 取得預約，避免與正在處理同一筆的 RPC 互相等待。

-- T4 待確認逾時 → expired
create function public.expire_pending_bookings(p_now timestamptz default now())
returns integer
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_b     bookings;
  v_count integer := 0;
begin
  for v_b in
    select * from bookings
     where status = 'pending' and expires_at <= p_now
     order by expires_at
     for update skip locked
  loop
    update bookings set status = 'expired', closed_at = p_now
     where id = v_b.id returning * into v_b;
    perform _log_booking_event(v_b, 'expired', 'system', null, 'pending');
    v_count := v_count + 1;
  end loop;
  return v_count;
end;
$$;

-- T8 已確認且服務結束 → completed（不是終止狀態，不設定 closed_at）
create function public.complete_finished_bookings(p_now timestamptz default now())
returns integer
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_b     bookings;
  v_count integer := 0;
begin
  for v_b in
    select * from bookings
     where status = 'confirmed' and ends_at <= p_now
     order by ends_at
     for update skip locked
  loop
    update bookings set status = 'completed'
     where id = v_b.id returning * into v_b;
    perform _log_booking_event(v_b, 'completed', 'system', null, 'confirmed');
    v_count := v_count + 1;
  end loop;
  return v_count;
end;
$$;

-- 寫入「狀態不變」的提醒事件；唯一索引保證每筆預約只寫一次，回傳是否寫入
create function public._log_reminder_event(p_booking public.bookings, p_event text, p_now timestamptz)
returns boolean
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_id bigint;
begin
  insert into booking_events (booking_id, event, actor, from_status, to_status, created_at)
  values (p_booking.id, p_event, 'system', p_booking.status, p_booking.status, p_now)
  on conflict (booking_id, event)
    where event in ('reminded_24h', 'reminded_1h', 'expiring_soon')
    do nothing
  returning id into v_id;
  return v_id is not null;
end;
$$;

-- 待確認剩不到 1 小時 → 提醒店家（確認期限本身 ≤ 1 小時的不發）
create function public.notify_expiring_soon(p_now timestamptz default now())
returns integer
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_b     bookings;
  v_count integer := 0;
begin
  for v_b in
    select * from bookings b
     where b.status = 'pending'
       and b.expires_at > p_now
       and b.expires_at - p_now <= interval '1 hour'
       and b.expires_at - b.created_at > interval '1 hour'
       and not exists (select 1 from booking_events e
                        where e.booking_id = b.id and e.event = 'expiring_soon')
     for update skip locked
  loop
    if _log_reminder_event(v_b, 'expiring_soon', p_now) then
      v_count := v_count + 1;
    end if;
  end loop;
  return v_count;
end;
$$;

-- 已確認的預約：開始前 24 小時、1 小時提醒客人
create function public.send_reminders(p_now timestamptz default now())
returns integer
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_b     bookings;
  v_count integer := 0;
begin
  for v_b in
    select * from bookings b
     where b.status = 'confirmed'
       and b.starts_at > p_now
       and b.starts_at - p_now <= interval '24 hours'
     for update skip locked
  loop
    if v_b.starts_at - p_now <= interval '1 hour' then
      -- 已進入最後 1 小時：只發 1 小時提醒，不補發 24 小時提醒
      if _log_reminder_event(v_b, 'reminded_1h', p_now) then
        v_count := v_count + 1;
      end if;
    elsif v_b.starts_at - v_b.created_at > interval '24 hours' then
      -- 下單時已不足 24 小時就不發 24 小時提醒
      if _log_reminder_event(v_b, 'reminded_24h', p_now) then
        v_count := v_count + 1;
      end if;
    end if;
  end loop;
  return v_count;
end;
$$;

-- 刪除 90 天前的已讀通知
create function public.cleanup_old_notifications(p_now timestamptz default now())
returns integer
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_count integer;
begin
  delete from notifications
   where read_at is not null and created_at < p_now - interval '90 days';
  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

-- 只給 pg_cron（以 postgres 執行）呼叫
revoke execute on function public.expire_pending_bookings(timestamptz) from public, anon, authenticated;
revoke execute on function public.complete_finished_bookings(timestamptz) from public, anon, authenticated;
revoke execute on function public._log_reminder_event(public.bookings, text, timestamptz) from public, anon, authenticated;
revoke execute on function public.notify_expiring_soon(timestamptz) from public, anon, authenticated;
revoke execute on function public.send_reminders(timestamptz) from public, anon, authenticated;
revoke execute on function public.cleanup_old_notifications(timestamptz) from public, anon, authenticated;
