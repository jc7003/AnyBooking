-- M4.5 預約狀態轉換（docs/04 §2、docs/06 §3）
-- confirm_booking（T2）、reject_booking（T3）、cancel_booking（T5、T6、T7）、mark_no_show（T9）
-- 通知與系統訊息由 M5 的 booking_events trigger 產生，這裡只寫事件。

-- ── 共用 ────────────────────────────────────────────────────

-- 鎖住預約（for update）並回傳呼叫者身分；無關的人一律 NOT_FOUND（不透露預約是否存在）
create function public._lock_booking_for(p_booking_id uuid, p_caller uuid)
returns public.actor_type
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_b bookings;
begin
  select * into v_b from bookings where id = p_booking_id for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'NOT_FOUND';
  end if;

  if v_b.customer_id = p_caller then
    return 'customer';
  elsif exists (select 1 from shops where id = v_b.shop_id and owner_id = p_caller) then
    return 'merchant';
  end if;
  raise exception using errcode = 'P0001', message = 'NOT_FOUND';
end;
$$;

create function public._log_booking_event(
  p_booking public.bookings, p_event text, p_actor public.actor_type, p_actor_id uuid,
  p_from public.booking_status, p_reason text default null
)
returns void
language sql
volatile
security definer
set search_path = public
as $$
  insert into booking_events (booking_id, event, actor, actor_id, from_status, to_status, payload)
  values (p_booking.id, p_event, p_actor, p_actor_id, p_from, p_booking.status,
          case when p_reason is null then '{}'::jsonb
               else jsonb_build_object('reason', p_reason) end)
$$;

-- ── T2 確認 ─────────────────────────────────────────────────
create function public._confirm_booking(p_booking_id uuid, p_caller uuid, p_now timestamptz)
returns public.bookings
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_b     bookings;
  v_actor actor_type;
begin
  v_actor := _lock_booking_for(p_booking_id, p_caller);
  select * into v_b from bookings where id = p_booking_id;
  if v_actor <> 'merchant' then
    raise exception using errcode = 'P0001', message = 'NOT_ALLOWED';
  end if;
  if v_b.status <> 'pending' or p_now >= v_b.expires_at then
    raise exception using errcode = 'P0001', message = 'INVALID_STATE';
  end if;

  update bookings set status = 'confirmed', confirmed_at = p_now
   where id = p_booking_id returning * into v_b;
  perform _log_booking_event(v_b, 'confirmed', 'merchant', p_caller, 'pending');
  return v_b;
end;
$$;

-- ── T3 拒絕 ─────────────────────────────────────────────────
create function public._reject_booking(
  p_booking_id uuid, p_reason text, p_caller uuid, p_now timestamptz
)
returns public.bookings
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_b      bookings;
  v_actor  actor_type;
  v_reason text := nullif(btrim(p_reason), '');
begin
  v_actor := _lock_booking_for(p_booking_id, p_caller);
  select * into v_b from bookings where id = p_booking_id;
  if v_actor <> 'merchant' then
    raise exception using errcode = 'P0001', message = 'NOT_ALLOWED';
  end if;
  if v_b.status <> 'pending' or p_now >= v_b.expires_at then
    raise exception using errcode = 'P0001', message = 'INVALID_STATE';
  end if;

  update bookings
     set status = 'rejected', cancelled_by = 'merchant', cancel_reason = v_reason, closed_at = p_now
   where id = p_booking_id returning * into v_b;
  perform _log_booking_event(v_b, 'rejected', 'merchant', p_caller, 'pending', v_reason);
  return v_b;
end;
$$;

-- ── T5、T6、T7 取消 ─────────────────────────────────────────
create function public._cancel_booking(
  p_booking_id uuid, p_reason text, p_caller uuid, p_now timestamptz
)
returns public.bookings
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_b      bookings;
  v_actor  actor_type;
  v_from   booking_status;
  v_reason text := nullif(btrim(p_reason), '');
begin
  v_actor := _lock_booking_for(p_booking_id, p_caller);
  select * into v_b from bookings where id = p_booking_id;
  v_from := v_b.status;

  if p_now >= v_b.starts_at
     or (v_actor = 'customer' and v_from not in ('pending', 'confirmed'))
     -- 店家要回絕待確認的預約應使用 reject_booking
     or (v_actor = 'merchant' and v_from <> 'confirmed') then
    raise exception using errcode = 'P0001', message = 'INVALID_STATE';
  end if;
  if v_actor = 'merchant' and v_reason is null then
    raise exception using errcode = 'P0001', message = 'REASON_REQUIRED';
  end if;

  update bookings
     set status = 'cancelled', cancelled_by = v_actor, cancel_reason = v_reason, closed_at = p_now
   where id = p_booking_id returning * into v_b;
  perform _log_booking_event(v_b, 'cancelled', v_actor, p_caller, v_from, v_reason);
  return v_b;
end;
$$;

-- ── T9 未到場 ───────────────────────────────────────────────
create function public._mark_no_show(p_booking_id uuid, p_caller uuid, p_now timestamptz)
returns public.bookings
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_b     bookings;
  v_actor actor_type;
  v_from  booking_status;
begin
  v_actor := _lock_booking_for(p_booking_id, p_caller);
  select * into v_b from bookings where id = p_booking_id;
  if v_actor <> 'merchant' then
    raise exception using errcode = 'P0001', message = 'NOT_ALLOWED';
  end if;
  v_from := v_b.status;
  if v_from not in ('confirmed', 'completed')
     or p_now < v_b.starts_at
     or p_now >= v_b.ends_at + interval '48 hours' then
    raise exception using errcode = 'P0001', message = 'INVALID_STATE';
  end if;

  update bookings set status = 'no_show', closed_at = p_now
   where id = p_booking_id returning * into v_b;
  perform _log_booking_event(v_b, 'no_show', 'merchant', p_caller, v_from);
  return v_b;
end;
$$;

-- ── 公開 RPC ────────────────────────────────────────────────
create function public.confirm_booking(p_booking_id uuid)
returns public.bookings language plpgsql volatile security definer set search_path = public as $$
begin
  if auth.uid() is null then
    raise exception using errcode = 'P0001', message = 'NOT_AUTHENTICATED';
  end if;
  return _confirm_booking(p_booking_id, auth.uid(), now());
end;
$$;

create function public.reject_booking(p_booking_id uuid, p_reason text default null)
returns public.bookings language plpgsql volatile security definer set search_path = public as $$
begin
  if auth.uid() is null then
    raise exception using errcode = 'P0001', message = 'NOT_AUTHENTICATED';
  end if;
  return _reject_booking(p_booking_id, p_reason, auth.uid(), now());
end;
$$;

create function public.cancel_booking(p_booking_id uuid, p_reason text default null)
returns public.bookings language plpgsql volatile security definer set search_path = public as $$
begin
  if auth.uid() is null then
    raise exception using errcode = 'P0001', message = 'NOT_AUTHENTICATED';
  end if;
  return _cancel_booking(p_booking_id, p_reason, auth.uid(), now());
end;
$$;

create function public.mark_no_show(p_booking_id uuid)
returns public.bookings language plpgsql volatile security definer set search_path = public as $$
begin
  if auth.uid() is null then
    raise exception using errcode = 'P0001', message = 'NOT_AUTHENTICATED';
  end if;
  return _mark_no_show(p_booking_id, auth.uid(), now());
end;
$$;

-- 內部函式不開放給 App
revoke execute on function public._lock_booking_for(uuid, uuid) from public, anon, authenticated;
revoke execute on function public._log_booking_event(public.bookings, text, public.actor_type, uuid, public.booking_status, text)
  from public, anon, authenticated;
revoke execute on function public._confirm_booking(uuid, uuid, timestamptz) from public, anon, authenticated;
revoke execute on function public._reject_booking(uuid, text, uuid, timestamptz) from public, anon, authenticated;
revoke execute on function public._cancel_booking(uuid, text, uuid, timestamptz) from public, anon, authenticated;
revoke execute on function public._mark_no_show(uuid, uuid, timestamptz) from public, anon, authenticated;

revoke execute on function public.confirm_booking(uuid) from public, anon;
revoke execute on function public.reject_booking(uuid, text) from public, anon;
revoke execute on function public.cancel_booking(uuid, text) from public, anon;
revoke execute on function public.mark_no_show(uuid) from public, anon;
grant execute on function public.confirm_booking(uuid) to authenticated;
grant execute on function public.reject_booking(uuid, text) to authenticated;
grant execute on function public.cancel_booking(uuid, text) to authenticated;
grant execute on function public.mark_no_show(uuid) to authenticated;
