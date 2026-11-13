-- M7.5 請假（docs/06 §4、docs/08 §2、docs/04 T10）
-- preview_time_off：列出會受影響的預約；create_time_off：同一個交易內取消並建立請假。
-- 內部函式接受 p_caller、p_now 以便測試。

-- 共用檢查：回傳呼叫者的店家 id
create function public._time_off_shop(
  p_starts_at timestamptz, p_ends_at timestamptz, p_caller uuid, p_now timestamptz
)
returns uuid
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_shop uuid;
begin
  select id into v_shop from shops where owner_id = p_caller;
  if v_shop is null then
    raise exception using errcode = 'P0001', message = 'NOT_ALLOWED';
  end if;
  if p_starts_at is null or p_ends_at is null
     or p_ends_at <= p_starts_at
     or p_starts_at < p_now - interval '5 minutes' then
    raise exception using errcode = 'P0001', message = 'INVALID_INPUT';
  end if;
  return v_shop;
end;
$$;

-- 受影響的預約：待確認／已確認、尚未開始、服務時間與請假重疊（緩衝不算）
create function public._time_off_affected(
  p_shop_id uuid, p_starts_at timestamptz, p_ends_at timestamptz, p_now timestamptz
)
returns setof public.bookings
language sql
stable
security definer
set search_path = public
as $$
  select * from bookings
   where shop_id = p_shop_id
     and status in ('pending', 'confirmed')
     and starts_at > p_now
     and tstzrange(starts_at, ends_at, '[)') && tstzrange(p_starts_at, p_ends_at, '[)')
   order by starts_at
$$;

-- ── preview_time_off ────────────────────────────────────────
create function public._preview_time_off(
  p_starts_at timestamptz, p_ends_at timestamptz, p_caller uuid, p_now timestamptz
)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_shop uuid := _time_off_shop(p_starts_at, p_ends_at, p_caller, p_now);
begin
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'id', b.id,
             'customer_id', b.customer_id,
             'customer_name', coalesce(p.display_name, ''),
             'service_name', b.service_name,
             'starts_at', b.starts_at,
             'ends_at', b.ends_at,
             'status', b.status
           ) order by b.starts_at)
      from _time_off_affected(v_shop, p_starts_at, p_ends_at, p_now) b
      left join profiles p on p.id = b.customer_id
  ), '[]'::jsonb);
end;
$$;

create function public.preview_time_off(p_starts_at timestamptz, p_ends_at timestamptz)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    raise exception using errcode = 'P0001', message = 'NOT_AUTHENTICATED';
  end if;
  return _preview_time_off(p_starts_at, p_ends_at, auth.uid(), now());
end;
$$;

-- ── create_time_off ─────────────────────────────────────────
create function public._create_time_off(
  p_starts_at timestamptz, p_ends_at timestamptz, p_reason text, p_message text,
  p_caller uuid, p_now timestamptz
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_shop    uuid := _time_off_shop(p_starts_at, p_ends_at, p_caller, p_now);
  v_message text := nullif(btrim(p_message), '');
  v_b       bookings;
  v_ids     uuid[] := '{}';
  v_id      uuid;
begin
  -- 鎖住受影響的預約（等待正在處理同一筆的 RPC，避免狀態被同時改變）
  for v_b in
    select b.* from bookings b
     where b.id in (select a.id from _time_off_affected(v_shop, p_starts_at, p_ends_at, p_now) a)
     order by b.starts_at
     for update
  loop
    -- 鎖定期間狀態可能已改變（例如客人剛好取消）
    continue when v_b.status not in ('pending', 'confirmed');
    if v_message is null then
      raise exception using errcode = 'P0001', message = 'REASON_REQUIRED';
    end if;
    if char_length(v_message) > 1000 then
      raise exception using errcode = 'P0001', message = 'INVALID_INPUT';
    end if;

    update bookings
       set status = 'cancelled', cancelled_by = 'merchant', cancel_reason = v_message, closed_at = p_now
     where id = v_b.id;
    insert into booking_events (booking_id, event, actor, actor_id, from_status, to_status, payload)
    values (v_b.id, 'cancelled', 'merchant', p_caller, v_b.status, 'cancelled',
            jsonb_build_object('reason', v_message, 'source', 'time_off'));
    v_ids := v_ids || v_b.id;
  end loop;

  insert into time_off (shop_id, starts_at, ends_at, reason)
  values (v_shop, p_starts_at, p_ends_at, nullif(btrim(p_reason), ''))
  returning id into v_id;

  return jsonb_build_object('time_off_id', v_id, 'cancelled_booking_ids', to_jsonb(v_ids));
end;
$$;

create function public.create_time_off(
  p_starts_at timestamptz, p_ends_at timestamptz,
  p_reason text default null, p_message_to_customers text default null
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    raise exception using errcode = 'P0001', message = 'NOT_AUTHENTICATED';
  end if;
  return _create_time_off(p_starts_at, p_ends_at, p_reason, p_message_to_customers, auth.uid(), now());
end;
$$;

revoke execute on function public._time_off_shop(timestamptz, timestamptz, uuid, timestamptz) from public, anon, authenticated;
revoke execute on function public._time_off_affected(uuid, timestamptz, timestamptz, timestamptz) from public, anon, authenticated;
revoke execute on function public._preview_time_off(timestamptz, timestamptz, uuid, timestamptz) from public, anon, authenticated;
revoke execute on function public._create_time_off(timestamptz, timestamptz, text, text, uuid, timestamptz) from public, anon, authenticated;
revoke execute on function public.preview_time_off(timestamptz, timestamptz) from public, anon;
revoke execute on function public.create_time_off(timestamptz, timestamptz, text, text) from public, anon;
grant execute on function public.preview_time_off(timestamptz, timestamptz) to authenticated;
grant execute on function public.create_time_off(timestamptz, timestamptz, text, text) to authenticated;
