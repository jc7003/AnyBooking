-- M5.5／5.7 裝置 token 與通知已讀（docs/06 §6）

-- 登入後、token 更新時呼叫。token 已屬於別人（同一支手機換帳號）→ 改為屬於目前使用者
create function public.register_device(p_fcm_token text, p_platform text)
returns void
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_uid   uuid := auth.uid();
  v_token text := nullif(btrim(p_fcm_token), '');
begin
  if v_uid is null then
    raise exception using errcode = 'P0001', message = 'NOT_AUTHENTICATED';
  end if;
  if v_token is null or p_platform is null or p_platform not in ('ios', 'android') then
    raise exception using errcode = 'P0001', message = 'INVALID_INPUT';
  end if;

  insert into devices (user_id, fcm_token, platform)
  values (v_uid, v_token, p_platform)
  on conflict (fcm_token) do update
    set user_id = excluded.user_id, platform = excluded.platform, updated_at = now();
end;
$$;

-- 登出時呼叫；只刪除屬於自己的 token
create function public.unregister_device(p_fcm_token text)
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
  delete from devices where fcm_token = p_fcm_token and user_id = auth.uid();
end;
$$;

-- 標為已讀；空陣列 = 全部。只更新自己尚未讀過的通知
create function public.mark_notifications_read(p_ids bigint[])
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
  update notifications
     set read_at = now()
   where user_id = auth.uid()
     and read_at is null
     and (coalesce(cardinality(p_ids), 0) = 0 or id = any (p_ids));
end;
$$;

revoke execute on function public.register_device(text, text) from public, anon;
revoke execute on function public.unregister_device(text) from public, anon;
revoke execute on function public.mark_notifications_read(bigint[]) from public, anon;
grant execute on function public.register_device(text, text) to authenticated;
grant execute on function public.unregister_device(text) to authenticated;
grant execute on function public.mark_notifications_read(bigint[]) to authenticated;
