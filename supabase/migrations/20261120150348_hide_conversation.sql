-- 移除對話（docs/06 §4 hide_conversation、docs/08 §1.8）
-- 一般對話只隱藏自己這一方；對方已刪除帳號時刪除整個對話（訊息隨之刪除）

alter table public.conversations
  add column customer_hidden_at timestamptz,
  add column merchant_hidden_at timestamptz;

create function public._hide_conversation(
  p_conversation_id uuid, p_caller uuid, p_now timestamptz
)
returns text
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_role actor_type;
begin
  -- 不是參與者 → NOT_FOUND；同時鎖住對話
  v_role := _conversation_role(p_conversation_id, p_caller);

  if exists (select 1 from conversations
              where id = p_conversation_id and party_deleted_at is not null) then
    delete from conversations where id = p_conversation_id;
    return 'deleted';
  end if;

  -- 隱藏前的訊息一併視為已讀，重新出現時只有新訊息算未讀
  if v_role = 'customer' then
    update conversations
       set customer_hidden_at = p_now, customer_last_read_at = p_now
     where id = p_conversation_id;
  else
    update conversations
       set merchant_hidden_at = p_now, merchant_last_read_at = p_now
     where id = p_conversation_id;
  end if;
  return 'hidden';
end;
$$;

create function public.hide_conversation(p_conversation_id uuid)
returns text
language plpgsql
volatile
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    raise exception using errcode = 'P0001', message = 'NOT_AUTHENTICATED';
  end if;
  return _hide_conversation(p_conversation_id, auth.uid(), now());
end;
$$;

revoke execute on function public._hide_conversation(uuid, uuid, timestamptz) from public, anon, authenticated;
revoke execute on function public.hide_conversation(uuid) from public, anon;
grant execute on function public.hide_conversation(uuid) to authenticated;
