-- M4.4 create_booking（docs/06 §3、docs/05 §3 G）

create function public._create_booking(
  p_shop_id uuid, p_service_id uuid, p_starts_at timestamptz, p_note text,
  p_caller uuid, p_now timestamptz
)
returns public.bookings
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_tz       text;
  v_service  services;
  v_settings shop_settings;
  v_note     text := nullif(btrim(p_note), '');
  v_ends_at  timestamptz;
  v_booking  bookings;
begin
  -- 1. 不能預約自己的店
  if exists (select 1 from shops where id = p_shop_id and owner_id = p_caller) then
    raise exception using errcode = 'P0001', message = 'NOT_ALLOWED';
  end if;

  if v_note is not null and char_length(v_note) > 200 then
    raise exception using errcode = 'P0001', message = 'INVALID_INPUT';
  end if;

  -- 2. 同一位客人、同一店、同一天的建立動作排隊執行，
  --    避免兩筆同時通過每日上限檢查。鎖在交易結束時自動釋放。
  select timezone into v_tz from shops where id = p_shop_id;
  if v_tz is not null and p_starts_at is not null then
    perform pg_advisory_xact_lock(hashtext(
      p_shop_id::text || p_caller::text || local_date(p_starts_at, v_tz)::text));
  end if;

  -- 3. 與時段查詢共用同一套規則再驗證一次（取得鎖之後才查，才看得到剛送出的預約）
  perform _check_slot(p_shop_id, p_service_id, p_starts_at, p_caller, p_now);

  -- 4. 建立預約，寫入快照
  select * into v_service from services where id = p_service_id;
  select * into v_settings from shop_settings where shop_id = p_shop_id;
  v_ends_at := p_starts_at + make_interval(mins => v_service.duration_minutes);

  begin
    insert into bookings (
      shop_id, customer_id, service_id,
      service_name, duration_minutes, price, buffer_minutes,
      starts_at, ends_at, blocked_until,
      status, expires_at, customer_note
    ) values (
      p_shop_id, p_caller, p_service_id,
      v_service.name, v_service.duration_minutes, v_service.price, v_settings.buffer_minutes,
      p_starts_at, v_ends_at,
      ceil_to_30min(v_ends_at + make_interval(mins => v_settings.buffer_minutes)),
      'pending',
      least(p_now + make_interval(hours => v_settings.confirm_timeout_hours), p_starts_at),
      v_note
    )
    returning * into v_booking;
  exception
    -- 5. 併發：另一筆預約在檢查之後才寫入 → exclusion constraint 擋下
    when exclusion_violation then
      raise exception using errcode = 'P0001', message = 'SLOT_UNAVAILABLE';
    when check_violation then
      raise exception using errcode = 'P0001', message = 'INVALID_INPUT';
  end;

  -- 6. 對話串（一位客人 ↔ 一家店只有一個）
  insert into conversations (shop_id, customer_id)
  values (p_shop_id, p_caller)
  on conflict (shop_id, customer_id) do nothing;

  -- 7. 事件紀錄（通知與系統訊息由 M5 的 trigger 依此產生）
  insert into booking_events (booking_id, event, actor, actor_id, from_status, to_status)
  values (v_booking.id, 'created', 'customer', p_caller, null, 'pending');

  return v_booking;
end;
$$;

create function public.create_booking(
  p_shop_id uuid, p_service_id uuid, p_starts_at timestamptz, p_note text default null
)
returns public.bookings
language plpgsql
volatile
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    raise exception using errcode = 'P0001', message = 'NOT_AUTHENTICATED';
  end if;
  return _create_booking(p_shop_id, p_service_id, p_starts_at, p_note, auth.uid(), now());
end;
$$;

revoke execute on function public._create_booking(uuid, uuid, timestamptz, text, uuid, timestamptz)
  from public, anon, authenticated;
revoke execute on function public.create_booking(uuid, uuid, timestamptz, text) from public, anon;
grant execute on function public.create_booking(uuid, uuid, timestamptz, text) to authenticated;
