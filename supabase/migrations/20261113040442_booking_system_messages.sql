-- M7.2 預約事件 → 對話中的系統訊息（docs/04 §3、docs/06 §5）
-- 與通知同一個 trigger；文案集中在 render_system_message()。

-- ── 系統訊息文案（唯一修改處）。不寫訊息的事件回傳 null ───────────────
create function public.render_system_message(p_event public.booking_events)
returns text
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_b      bookings;
  v_tz     text;
  v_reason text := nullif(btrim(p_event.payload ->> 'reason'), '');
  v_suffix text;
begin
  select * into v_b from bookings where id = p_event.booking_id;
  select timezone into v_tz from shops where id = v_b.shop_id;
  v_suffix := case when v_reason is null then '' else '：' || v_reason end;

  return case p_event.event
    when 'created'   then format('已送出 %s %s的預約', fmt_shop_datetime(v_b.starts_at, v_tz), v_b.service_name)
    when 'confirmed' then '店家已確認預約'
    when 'rejected'  then '店家無法接受此預約' || v_suffix
    when 'expired'   then '預約因逾時未確認已失效'
    when 'cancelled' then
      case
        when p_event.actor = 'customer' then '客人已取消預約'
        -- 請假：店家填寫的訊息就是系統訊息本身
        when p_event.actor = 'merchant' and p_event.payload ->> 'source' = 'time_off'
          then coalesce(v_reason, '店家臨時休息，預約已取消')
        when p_event.actor = 'merchant' then '店家已取消預約' || v_suffix
        else '對方帳號已刪除，預約已取消'
      end
    -- completed、no_show、expiring_soon、reminded_*：不寫系統訊息
    else null
  end;
end;
$$;

-- ── trigger：先寫系統訊息（必要時建立對話），再寫通知 ───────────────
create or replace function public.on_booking_event()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_b    bookings;
  v_body text;
  v_conv uuid;
begin
  v_body := render_system_message(new);
  if v_body is not null then
    select * into v_b from bookings where id = new.booking_id;
    insert into conversations (shop_id, customer_id)
    values (v_b.shop_id, v_b.customer_id)
    on conflict (shop_id, customer_id) do nothing;
    select id into v_conv from conversations
     where shop_id = v_b.shop_id and customer_id = v_b.customer_id;

    insert into messages (conversation_id, sender_id, kind, body, booking_id, created_at)
    values (v_conv, null, 'system', left(v_body, 1000), v_b.id, new.created_at);

    -- 操作者自己的動作不算未讀；system 事件雙方都算未讀
    update conversations set
      last_message_at       = new.created_at,
      last_message_preview  = left(v_body, 100),
      customer_last_read_at = case when new.actor = 'customer' then new.created_at else customer_last_read_at end,
      merchant_last_read_at = case when new.actor = 'merchant' then new.created_at else merchant_last_read_at end
    where id = v_conv;
  end if;

  insert into notifications (user_id, type, title, body, data)
  select r.user_id, r.type, r.title, r.body, r.data
    from render_notification(new) r
   where r.user_id is not null;
  return null;
end;
$$;

revoke execute on function public.render_system_message(public.booking_events) from public, anon, authenticated;
