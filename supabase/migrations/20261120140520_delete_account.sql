-- M8.4 刪除帳號的資料處理（docs/06 §7、docs/04 T11）
-- 只能由 Edge Function `delete-account`（service role）呼叫：它會先確認使用者剛輸入過 Email 驗證碼，
-- 所以這裡不提供以 auth.uid() 呼叫的公開版本。刪除 auth 使用者由 Edge Function 處理。

create function public._delete_account(p_caller uuid, p_now timestamptz default now())
returns uuid[]
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_b   bookings;
  v_ids uuid[] := '{}';
begin
  if p_caller is null then
    raise exception using errcode = 'P0001', message = 'NOT_AUTHENTICATED';
  end if;
  if not exists (select 1 from profiles where id = p_caller) then
    raise exception using errcode = 'P0001', message = 'NOT_FOUND';
  end if;

  -- 1. 取消尚未開始的有效預約（作為客人，或作為店家擁有者）
  --    鎖住後再檢查狀態：避免與正在處理同一筆的 RPC 同時改變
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
            jsonb_build_object('source', 'account_deleted'));
    v_ids := v_ids || v_b.id;
  end loop;

  -- 2. 店家停止公開
  update shops set is_published = false where owner_id = p_caller;

  -- 3. 匿名化個人資料（保留這一列，歷史預約與對話才不會斷掉）
  update profiles
     set display_name = '已刪除的使用者', phone = null, avatar_path = null,
         deleted_at = coalesce(deleted_at, p_now)
   where id = p_caller;

  -- 4. 刪除裝置與自己的通知（步驟 1 也會寫給自己）
  delete from devices where user_id = p_caller;
  delete from notifications where user_id = p_caller;

  return v_ids;
end;
$$;

revoke execute on function public._delete_account(uuid, timestamptz) from public, anon, authenticated;
grant execute on function public._delete_account(uuid, timestamptz) to service_role;
