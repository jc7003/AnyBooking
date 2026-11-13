-- M7.1 對話 RPC（docs/06 §5、docs/08 §1、docs/07 §1.2）
-- send_message、mark_conversation_read、get_or_create_conversation
-- 內部函式（_ 開頭）接受 p_caller、p_now 以便測試；公開函式只做登入檢查。

-- 取得呼叫者在對話中的身分並鎖住對話；不是參與者一律 NOT_FOUND
create function public._conversation_role(p_conversation_id uuid, p_caller uuid)
returns public.actor_type
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_c conversations;
begin
  select * into v_c from conversations where id = p_conversation_id for update;
  if found then
    if v_c.customer_id = p_caller then
      return 'customer';
    elsif exists (select 1 from shops where id = v_c.shop_id and owner_id = p_caller) then
      return 'merchant';
    end if;
  end if;
  raise exception using errcode = 'P0001', message = 'NOT_FOUND';
end;
$$;

-- ── send_message ────────────────────────────────────────────
create function public._send_message(
  p_conversation_id uuid, p_body text, p_caller uuid, p_now timestamptz
)
returns public.messages
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_role   actor_type;
  v_c      conversations;
  v_shop   shops;
  v_body   text := btrim(coalesce(p_body, ''));
  v_msg    messages;
  v_sender text;
  v_to     uuid;
begin
  v_role := _conversation_role(p_conversation_id, p_caller);
  if char_length(v_body) not between 1 and 1000 then
    raise exception using errcode = 'P0001', message = 'INVALID_INPUT';
  end if;

  select * into v_c from conversations where id = p_conversation_id;
  select * into v_shop from shops where id = v_c.shop_id;
  if v_role = 'customer' and exists (
    select 1 from shop_blocks where shop_id = v_c.shop_id and customer_id = p_caller
  ) then
    raise exception using errcode = 'P0001', message = 'BLOCKED';
  end if;

  insert into messages (conversation_id, sender_id, kind, body, created_at)
  values (p_conversation_id, p_caller, 'text', v_body, p_now)
  returning * into v_msg;

  update conversations set
    last_message_at       = p_now,
    last_message_preview  = left(v_body, 100),
    customer_last_read_at = case when v_role = 'customer' then p_now else customer_last_read_at end,
    merchant_last_read_at = case when v_role = 'merchant' then p_now else merchant_last_read_at end
  where id = p_conversation_id;

  -- 通知對方（docs/07 §1.2）
  if v_role = 'customer' then
    select coalesce(nullif(display_name, ''), '客人') into v_sender
      from profiles where id = p_caller;
    v_to := v_shop.owner_id;
  else
    v_sender := v_shop.name;
    v_to := v_c.customer_id;
  end if;
  insert into notifications (user_id, type, title, body, data)
  values (v_to, 'new_message', v_sender,
          case when char_length(v_body) > 50 then left(v_body, 50) || '…' else v_body end,
          jsonb_build_object('route', '/chats/' || p_conversation_id,
                             'conversation_id', p_conversation_id));
  return v_msg;
end;
$$;

create function public.send_message(p_conversation_id uuid, p_body text)
returns public.messages
language plpgsql
volatile
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    raise exception using errcode = 'P0001', message = 'NOT_AUTHENTICATED';
  end if;
  return _send_message(p_conversation_id, p_body, auth.uid(), now());
end;
$$;

-- ── mark_conversation_read ──────────────────────────────────
create function public._mark_conversation_read(
  p_conversation_id uuid, p_caller uuid, p_now timestamptz
)
returns void
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_role actor_type;
begin
  v_role := _conversation_role(p_conversation_id, p_caller);
  if v_role = 'customer' then
    update conversations set customer_last_read_at = p_now where id = p_conversation_id;
  else
    update conversations set merchant_last_read_at = p_now where id = p_conversation_id;
  end if;
end;
$$;

create function public.mark_conversation_read(p_conversation_id uuid)
returns void
language plpgsql
volatile
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    raise exception using errcode = 'P0001', message = 'NOT_AUTHENTICATED';
  end if;
  perform _mark_conversation_read(p_conversation_id, auth.uid(), now());
end;
$$;

-- ── get_or_create_conversation ──────────────────────────────
create function public._get_or_create_conversation(p_shop_id uuid, p_caller uuid)
returns public.conversations
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_c conversations;
begin
  -- 曾經有過預約（任何狀態）才可以；自己的店沒有預約紀錄，自然也不行
  if not exists (select 1 from bookings where shop_id = p_shop_id and customer_id = p_caller) then
    raise exception using errcode = 'P0001', message = 'NOT_ALLOWED';
  end if;
  insert into conversations (shop_id, customer_id)
  values (p_shop_id, p_caller)
  on conflict (shop_id, customer_id) do nothing;
  select * into v_c from conversations where shop_id = p_shop_id and customer_id = p_caller;
  return v_c;
end;
$$;

create function public.get_or_create_conversation(p_shop_id uuid)
returns public.conversations
language plpgsql
volatile
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    raise exception using errcode = 'P0001', message = 'NOT_AUTHENTICATED';
  end if;
  return _get_or_create_conversation(p_shop_id, auth.uid());
end;
$$;

revoke execute on function public._conversation_role(uuid, uuid) from public, anon, authenticated;
revoke execute on function public._send_message(uuid, text, uuid, timestamptz) from public, anon, authenticated;
revoke execute on function public._mark_conversation_read(uuid, uuid, timestamptz) from public, anon, authenticated;
revoke execute on function public._get_or_create_conversation(uuid, uuid) from public, anon, authenticated;
revoke execute on function public.send_message(uuid, text) from public, anon;
revoke execute on function public.mark_conversation_read(uuid) from public, anon;
revoke execute on function public.get_or_create_conversation(uuid) from public, anon;
grant execute on function public.send_message(uuid, text) to authenticated;
grant execute on function public.mark_conversation_read(uuid) to authenticated;
grant execute on function public.get_or_create_conversation(uuid) to authenticated;
