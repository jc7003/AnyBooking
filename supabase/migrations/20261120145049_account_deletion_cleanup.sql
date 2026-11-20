-- M8.4 刪除帳號後的整理（docs/06 §7、docs/04 T11、docs/08 §1.6.1）
-- 1. conversations.party_deleted_at：任一方刪除帳號後關閉對話，不能再傳文字訊息
-- 2. 帳號刪除取消的預約只通知對方，且不帶導向路徑（預約隨後被刪除）
-- 3. _delete_account：通知後刪除尚未開始的預約；關閉對話並寫系統訊息

alter table public.conversations add column party_deleted_at timestamptz;

-- ── 已關閉的對話不能再傳文字訊息（send_message 經由這個 trigger 回傳 NOT_ALLOWED）──
create function public.reject_message_to_deleted_party()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.kind = 'text' and exists (
    select 1 from conversations
     where id = new.conversation_id and party_deleted_at is not null
  ) then
    raise exception using errcode = 'P0001', message = 'NOT_ALLOWED';
  end if;
  return new;
end;
$$;

revoke execute on function public.reject_message_to_deleted_party() from public, anon, authenticated;

create trigger reject_message_to_deleted_party
  before insert on public.messages
  for each row execute function public.reject_message_to_deleted_party();

-- ── 通知文案：帳號刪除只通知對方（其餘與 20261112090907 相同）──────────
CREATE OR REPLACE FUNCTION public.render_notification(p_event booking_events)
 RETURNS TABLE(user_id uuid, type text, title text, body text, data jsonb)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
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
      -- system（帳號刪除）：只通知對方；預約隨後會被刪除，所以不帶導向路徑
      if p_event.payload ->> 'deleted_user' = v_b.customer_id::text then
        return query select v_shop.owner_id, 'booking_cancelled', '預約已取消',
          format('%s 的 %s %s 預約已取消（對方帳號已刪除）', v_customer, v_when, v_b.service_name),
          '{}'::jsonb;
      else
        return query select v_b.customer_id, 'booking_cancelled', '預約已取消',
          format('%s %s %s 的預約已取消（對方帳號已刪除）', v_shop.name, v_when, v_b.service_name),
          '{}'::jsonb;
      end if;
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
$function$;

revoke execute on function public.render_notification(public.booking_events) from public, anon, authenticated;

-- ── 刪除帳號 ─────────────────────────────────────────────────
create or replace function public._delete_account(p_caller uuid, p_now timestamptz default now())
returns uuid[]
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_b    bookings;
  v_ids  uuid[] := '{}';
  v_conv conversations;
  v_note constant text := '對方已刪除帳號，無法再傳送訊息';
begin
  if p_caller is null then
    raise exception using errcode = 'P0001', message = 'NOT_AUTHENTICATED';
  end if;
  if not exists (select 1 from profiles where id = p_caller) then
    raise exception using errcode = 'P0001', message = 'NOT_FOUND';
  end if;

  -- 1. 尚未開始的有效預約（作為客人，或作為店家擁有者）：先取消讓 trigger 通知對方，再刪除
  for v_b in
    select b.* from bookings b
     where b.status in ('pending', 'confirmed')
       and b.starts_at > p_now
       and (b.customer_id = p_caller
            or b.shop_id in (select s.id from shops s where s.owner_id = p_caller))
     order by b.starts_at
     for update
  loop
    continue when v_b.status not in ('pending', 'confirmed');
    update bookings
       set status = 'cancelled', cancelled_by = 'system', closed_at = p_now
     where id = v_b.id;
    -- trigger 依此通知對方並寫系統訊息「對方帳號已刪除，預約已取消」
    insert into booking_events (booking_id, event, actor, actor_id, from_status, to_status, payload)
    values (v_b.id, 'cancelled', 'system', null, v_b.status, 'cancelled',
            jsonb_build_object('source', 'account_deleted', 'deleted_user', p_caller));
    v_ids := v_ids || v_b.id;
  end loop;

  -- 系統訊息保留但不再連結預約；booking_events 隨預約刪除
  update messages set booking_id = null where booking_id = any(v_ids);
  delete from bookings where id = any(v_ids);

  -- 2. 店家停止公開
  update shops set is_published = false where owner_id = p_caller;

  -- 3. 關閉自己參與的對話並告知對方（已關閉的不重複寫）
  for v_conv in
    select c.* from conversations c
     where c.party_deleted_at is null
       and (c.customer_id = p_caller
            or c.shop_id in (select s.id from shops s where s.owner_id = p_caller))
     for update
  loop
    insert into messages (conversation_id, sender_id, kind, body, created_at)
    values (v_conv.id, null, 'system', v_note, p_now);
    update conversations set
      party_deleted_at     = p_now,
      last_message_at      = p_now,
      last_message_preview = v_note
    where id = v_conv.id;
  end loop;

  -- 4. 匿名化個人資料（保留這一列，歷史預約與對話才不會斷掉）
  update profiles
     set display_name = '已刪除的使用者', phone = null, avatar_path = null,
         deleted_at = coalesce(deleted_at, p_now)
   where id = p_caller;

  -- 5. 刪除裝置與自己的通知
  delete from devices where user_id = p_caller;
  delete from notifications where user_id = p_caller;

  return v_ids;
end;
$$;

revoke execute on function public._delete_account(uuid, timestamptz) from public, anon, authenticated;
grant execute on function public._delete_account(uuid, timestamptz) to service_role;
