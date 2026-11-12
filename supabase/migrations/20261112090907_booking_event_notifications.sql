-- M5.1 booking_events → notifications（docs/07 §1、docs/04 §3、docs/06 §8）
-- 系統訊息（messages）在 M7 加入同一個 trigger。

-- ── 時間格式（店家時區）──────────────────────────────────────
-- M/d（E）HH:mm，例：11/14（五）14:00
create function public.fmt_shop_datetime(p_ts timestamptz, p_tz text)
returns text
language sql
stable
parallel safe
set search_path = ''
as $$
  select to_char(l, 'FMMM/FMDD') || '（'
         || (array['日','一','二','三','四','五','六'])[extract(dow from l)::int + 1]
         || '）' || to_char(l, 'HH24:MI')
    from (select p_ts at time zone p_tz as l) t
$$;

-- M/d HH:mm（確認期限），例：11/14 02:00
create function public.fmt_shop_short(p_ts timestamptz, p_tz text)
returns text
language sql
stable
parallel safe
set search_path = ''
as $$
  select to_char(p_ts at time zone p_tz, 'FMMM/FMDD HH24:MI')
$$;

-- ── 通知文案（唯一修改處）──────────────────────────────────────
-- 依一筆 booking_events 產生要寫入的通知（0～2 筆）
create function public.render_notification(p_event public.booking_events)
returns table (user_id uuid, type text, title text, body text, data jsonb)
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_b        bookings;
  v_shop     shops;
  v_tz       text;
  v_customer text;
  v_when     text;
  v_reason   text := nullif(btrim(p_event.payload ->> 'reason'), '');
  v_suffix   text;
  v_conv     uuid;
  v_c_data   jsonb;
  v_m_data   jsonb;
begin
  select * into v_b from bookings where id = p_event.booking_id;
  select * into v_shop from shops where id = v_b.shop_id;
  v_tz := v_shop.timezone;
  select coalesce(nullif(display_name, ''), '客人') into v_customer
    from profiles where id = v_b.customer_id;
  v_when   := fmt_shop_datetime(v_b.starts_at, v_tz);
  v_suffix := case when v_reason is null then '' else '：' || v_reason end;
  v_c_data := jsonb_build_object('route', '/bookings/' || v_b.id, 'booking_id', v_b.id);
  v_m_data := jsonb_build_object('route', '/merchant/bookings/' || v_b.id, 'booking_id', v_b.id);

  case p_event.event
  when 'created' then
    return query select v_shop.owner_id, 'booking_created', '新預約待確認',
      format('%s 預約 %s %s，請於 %s 前確認',
             v_customer, v_when, v_b.service_name, fmt_shop_short(v_b.expires_at, v_tz)),
      v_m_data;

  when 'confirmed' then
    return query select v_b.customer_id, 'booking_confirmed', '預約已確認',
      format('%s 已確認 %s %s', v_shop.name, v_when, v_b.service_name),
      v_c_data;

  when 'rejected' then
    return query select v_b.customer_id, 'booking_rejected', '預約未成立',
      format('%s 無法接受 %s 的預約%s', v_shop.name, v_when, v_suffix),
      v_c_data;

  when 'expired' then
    return query select v_b.customer_id, 'booking_expired', '預約已失效',
      format('店家未於期限內回應，%s 的時段已釋放', v_when),
      jsonb_build_object('route', '/shops/' || v_b.shop_id, 'booking_id', v_b.id);

  when 'cancelled' then
    if p_event.actor = 'customer' then
      return query select v_shop.owner_id, 'booking_cancelled', '預約已取消',
        format('%s 已取消 %s %s', v_customer, v_when, v_b.service_name),
        v_m_data;
    elsif p_event.actor = 'merchant' and p_event.payload ->> 'source' = 'time_off' then
      select id into v_conv from conversations
       where shop_id = v_b.shop_id and customer_id = v_b.customer_id;
      return query select v_b.customer_id, 'booking_cancelled_time_off', '店家臨時休息',
        format('%s %s 臨時休息，你的預約已取消%s',
               v_shop.name, to_char(v_b.starts_at at time zone v_tz, 'FMMM/FMDD'), v_suffix),
        jsonb_build_object('route', '/chats/' || v_conv, 'booking_id', v_b.id);
    elsif p_event.actor = 'merchant' then
      return query select v_b.customer_id, 'booking_cancelled', '預約已取消',
        format('%s 已取消 %s %s%s', v_shop.name, v_when, v_b.service_name, v_suffix),
        v_c_data;
    else
      -- system（帳號刪除）：雙方都通知；被刪除的一方沒有裝置，不會收到推播
      return query
        select v_b.customer_id, 'booking_cancelled', '預約已取消',
               format('%s %s %s 的預約已取消', v_shop.name, v_when, v_b.service_name), v_c_data
        union all
        select v_shop.owner_id, 'booking_cancelled', '預約已取消',
               format('%s 的 %s %s 預約已取消', v_customer, v_when, v_b.service_name), v_m_data;
    end if;

  when 'expiring_soon' then
    return query select v_shop.owner_id, 'booking_expiring_soon', '預約即將逾時',
      format('%s 的預約將在 1 小時後失效，請盡快確認', v_customer),
      v_m_data;

  when 'reminded_24h' then
    return query select v_b.customer_id, 'reminder_24h', '明天有預約',
      format('%s %s %s',
             case when local_date(v_b.starts_at, v_tz) = local_date(p_event.created_at, v_tz) + 1
                  then '明天 ' || to_char(v_b.starts_at at time zone v_tz, 'HH24:MI')
                  else v_when end,
             v_shop.name, v_b.service_name),
      v_c_data;

  when 'reminded_1h' then
    return query select v_b.customer_id, 'reminder_1h', '預約即將開始',
      format('%s %s %s%s',
             to_char(v_b.starts_at at time zone v_tz, 'HH24:MI'), v_shop.name, v_b.service_name,
             case when nullif(btrim(v_shop.address), '') is null then ''
                  else '，地址：' || v_shop.address end),
      v_c_data;

  else
    -- completed、no_show：不通知
    return;
  end case;
end;
$$;

-- ── trigger ─────────────────────────────────────────────────
create function public.on_booking_event()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into notifications (user_id, type, title, body, data)
  select r.user_id, r.type, r.title, r.body, r.data
    from render_notification(new) r
   where r.user_id is not null;
  return null;
end;
$$;

create trigger on_booking_event
  after insert on public.booking_events
  for each row execute function public.on_booking_event();

revoke execute on function public.render_notification(public.booking_events) from public, anon, authenticated;
revoke execute on function public.on_booking_event() from public, anon, authenticated;
