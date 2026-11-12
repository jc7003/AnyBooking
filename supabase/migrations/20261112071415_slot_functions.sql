-- M4.2 時段計算（docs/05）
--
-- 函式分層：
--   _slot_candidates   產生當天所有候選時段，並標記剔除原因（核心邏輯，只有一份）
--   _available_slots   決定 day_status、組成回傳的 JSON
--   _check_slot        create_booking 再驗證單一時段（與上面共用 _slot_candidates）
--   get_available_slots  App 呼叫的 RPC
--
-- 底線開頭的內部函式接受 p_caller、p_now，方便測試注入；
-- 因此**不開放**給 anon／authenticated 執行，App 只能呼叫公開的 RPC。

-- ── 共用檢查 ────────────────────────────────────────────────

-- 店家已公開，且服務屬於此店家並上架中；否則 SERVICE_NOT_AVAILABLE
create function public._assert_bookable(p_shop_id uuid, p_service_id uuid)
returns void
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  if not exists (
    select 1
      from shops sh
      join services sv on sv.shop_id = sh.id
     where sh.id = p_shop_id
       and sh.is_published
       and sv.id = p_service_id
       and sv.is_active
  ) then
    raise exception using errcode = 'P0001', message = 'SERVICE_NOT_AVAILABLE';
  end if;
end;
$$;

-- 客人在某店、某服務日期（店家時區）的有效預約數（pending + confirmed）
create function public._customer_day_count(
  p_shop_id uuid, p_customer_id uuid, p_date date, p_tz text
)
returns int
language sql
stable
security definer
set search_path = public
as $$
  select count(*)::int
    from bookings b
   where b.shop_id = p_shop_id
     and b.customer_id = p_customer_id
     and b.status in ('pending', 'confirmed')
     and local_date(b.starts_at, p_tz) = p_date
$$;

-- 日期是否在可預約範圍內：今天（店家時區）～ 今天 + N 個月
-- 月底依 PostgreSQL 的 date + interval 規則（1/31 + 1 個月 = 2/28）
create function public._in_booking_window(
  p_date date, p_now timestamptz, p_tz text, p_months int
)
returns boolean
language sql
stable
set search_path = public
as $$
  select p_date >= local_date(p_now, p_tz)
     and p_date <= (local_date(p_now, p_tz) + make_interval(months => p_months))::date
$$;

-- ── 候選時段（docs/05 §2 步驟 2～3）─────────────────────────
-- 回傳當天每個候選時段與剔除原因；reason 為 null 表示可預約。
-- 原因依序判斷：past → cutoff → time_off → taken
create function public._slot_candidates(
  p_shop_id uuid, p_service_id uuid, p_date date, p_now timestamptz
)
returns table (starts_at timestamptz, ends_at timestamptz, reason text)
language sql
stable
security definer
set search_path = public
as $$
  with s as (
    select sh.timezone as tz,
           st.buffer_minutes, st.lead_time_mode, st.lead_time_minutes, st.lead_time_prev_day_at,
           sv.duration_minutes as dur
      from shops sh
      join shop_settings st on st.shop_id = sh.id
      join services sv on sv.id = p_service_id and sv.shop_id = sh.id
     where sh.id = p_shop_id
  ),
  cand as (
    select t                                       as c_start,
           t + make_interval(mins => s.dur)        as c_end,
           -- 佔用範圍：[開始, ceil30(結束 + 緩衝))
           ceil_to_30min(t + make_interval(mins => s.dur + s.buffer_minutes)) as c_block_end,
           s.*
      from s
      join business_hours h
        on h.shop_id = p_shop_id
       and h.weekday = extract(isodow from p_date)::int
     cross join lateral generate_series(
       local_to_ts(p_date, h.open_time, s.tz),
       -- 服務本身必須在營業時段內（緩衝可以超出）
       local_to_ts(p_date, h.close_time, s.tz) - make_interval(mins => s.dur),
       interval '30 minutes'
     ) as t
  )
  select c.c_start, c.c_end,
         case
           when c.c_start <= p_now then 'past'
           when (c.lead_time_mode = 'minutes_before'
                 and p_now > c.c_start - make_interval(mins => c.lead_time_minutes))
             or (c.lead_time_mode = 'previous_day_at'
                 and p_now > local_to_ts(p_date - 1, c.lead_time_prev_day_at, c.tz))
             then 'cutoff'
           -- 服務本身不可與請假重疊（緩衝可以）
           when exists (
             select 1 from time_off o
              where o.shop_id = p_shop_id
                and tstzrange(o.starts_at, o.ends_at, '[)') && tstzrange(c.c_start, c.c_end, '[)')
           ) then 'time_off'
           -- 新時段的佔用範圍 vs 既有有效預約的佔用範圍（blocked_until 為建立時的快照）
           when exists (
             select 1 from bookings b
              where b.shop_id = p_shop_id
                and b.status in ('pending', 'confirmed')
                and tstzrange(b.starts_at, b.blocked_until, '[)')
                    && tstzrange(c.c_start, c.c_block_end, '[)')
           ) then 'taken'
         end
    from cand c
   order by c.c_start
$$;

-- ── 查詢某天的時段（docs/05 §1、§2 步驟 1、4）────────────────
create function public._available_slots(
  p_shop_id uuid, p_service_id uuid, p_date date, p_caller uuid, p_now timestamptz
)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_tz        text;
  v_settings  shop_settings;
  v_total     int;
  v_open      int;
  v_time_off  int;
  v_taken     int;
  v_slots     jsonb;
  v_status    text;
begin
  perform _assert_bookable(p_shop_id, p_service_id);
  select timezone into v_tz from shops where id = p_shop_id;
  select * into v_settings from shop_settings where shop_id = p_shop_id;

  if exists (select 1 from shop_blocks
              where shop_id = p_shop_id and customer_id = p_caller) then
    return jsonb_build_object('date', p_date, 'day_status', 'blocked', 'slots', '[]'::jsonb);
  end if;

  if not _in_booking_window(p_date, p_now, v_tz, v_settings.booking_window_months) then
    return jsonb_build_object('date', p_date, 'day_status', 'out_of_window', 'slots', '[]'::jsonb);
  end if;

  select count(*),
         count(*) filter (where c.reason is null),
         count(*) filter (where c.reason = 'time_off'),
         count(*) filter (where c.reason = 'taken'),
         coalesce(
           jsonb_agg(jsonb_build_object('starts_at', c.starts_at, 'ends_at', c.ends_at)
                     order by c.starts_at) filter (where c.reason is null),
           '[]'::jsonb)
    into v_total, v_open, v_time_off, v_taken, v_slots
    from _slot_candidates(p_shop_id, p_service_id, p_date, p_now) c;

  if v_open > 0 then
    v_status := case
      when v_settings.daily_limit_per_customer is not null
       and _customer_day_count(p_shop_id, p_caller, p_date, v_tz)
           >= v_settings.daily_limit_per_customer
        then 'limit_reached'   -- slots 照常回傳，App 顯示為灰色
      else 'open'
    end;
  elsif v_total = 0 or v_time_off = v_total then
    v_status := 'closed';
  elsif v_taken > 0 then
    v_status := 'full';
  else
    v_status := 'cutoff';
  end if;

  return jsonb_build_object(
    'date', p_date,
    'day_status', v_status,
    'slots', case when v_open > 0 then v_slots else '[]'::jsonb end
  );
end;
$$;

-- ── 再驗證單一時段（create_booking 使用）──────────────────────
-- 通過時不回傳任何東西；不通過時拋出 docs/06 §1 的錯誤碼
create function public._check_slot(
  p_shop_id uuid, p_service_id uuid, p_starts_at timestamptz, p_caller uuid, p_now timestamptz
)
returns void
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_tz       text;
  v_settings shop_settings;
  v_date     date;
  v_reason   text;
begin
  perform _assert_bookable(p_shop_id, p_service_id);
  select timezone into v_tz from shops where id = p_shop_id;
  select * into v_settings from shop_settings where shop_id = p_shop_id;

  if exists (select 1 from shop_blocks
              where shop_id = p_shop_id and customer_id = p_caller) then
    raise exception using errcode = 'P0001', message = 'BLOCKED';
  end if;

  -- 必須落在 :00／:30
  if p_starts_at is null
     or p_starts_at <> date_bin('30 minutes', p_starts_at, timestamptz '2000-01-01 00:00:00+00') then
    raise exception using errcode = 'P0001', message = 'INVALID_SLOT';
  end if;

  v_date := local_date(p_starts_at, v_tz);
  if not _in_booking_window(v_date, p_now, v_tz, v_settings.booking_window_months) then
    raise exception using errcode = 'P0001', message = 'OUT_OF_WINDOW';
  end if;

  select c.reason into v_reason
    from _slot_candidates(p_shop_id, p_service_id, v_date, p_now) c
   where c.starts_at = p_starts_at;
  if not found then
    -- 不在營業時段內
    raise exception using errcode = 'P0001', message = 'INVALID_SLOT';
  end if;

  if v_reason in ('past', 'cutoff') then
    raise exception using errcode = 'P0001', message = 'CUTOFF_PASSED';
  elsif v_reason in ('time_off', 'taken') then
    raise exception using errcode = 'P0001', message = 'SLOT_UNAVAILABLE';
  end if;

  if v_settings.daily_limit_per_customer is not null
     and _customer_day_count(p_shop_id, p_caller, v_date, v_tz)
         >= v_settings.daily_limit_per_customer then
    raise exception using errcode = 'P0001', message = 'DAILY_LIMIT_REACHED';
  end if;
end;
$$;

-- ── 公開 RPC ────────────────────────────────────────────────
create function public.get_available_slots(p_shop_id uuid, p_service_id uuid, p_date date)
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
  return _available_slots(p_shop_id, p_service_id, p_date, auth.uid(), now());
end;
$$;

-- 內部函式不開放給 App（可注入 p_caller／p_now）
revoke execute on function public._assert_bookable(uuid, uuid) from public, anon, authenticated;
revoke execute on function public._customer_day_count(uuid, uuid, date, text) from public, anon, authenticated;
revoke execute on function public._in_booking_window(date, timestamptz, text, int) from public, anon, authenticated;
revoke execute on function public._slot_candidates(uuid, uuid, date, timestamptz) from public, anon, authenticated;
revoke execute on function public._available_slots(uuid, uuid, date, uuid, timestamptz) from public, anon, authenticated;
revoke execute on function public._check_slot(uuid, uuid, timestamptz, uuid, timestamptz) from public, anon, authenticated;

revoke execute on function public.get_available_slots(uuid, uuid, date) from public, anon;
grant execute on function public.get_available_slots(uuid, uuid, date) to authenticated;
