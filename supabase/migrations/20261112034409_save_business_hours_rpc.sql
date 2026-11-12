-- M3.4 RPC save_business_hours（docs/06 §11、docs/09 §3.5）
-- 在同一個交易中取代呼叫者店家的全部營業時段。
-- 任何一筆不合法（格式、:00／:30、結束不晚於開始、同一天重疊）→ INVALID_INPUT，
-- 例外會讓整個呼叫回滾，原本的時段不會被刪除。

create function public.save_business_hours(p_hours jsonb)
returns setof public.business_hours
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid  uuid := auth.uid();
  v_shop uuid;
begin
  if v_uid is null then
    raise exception using errcode = 'P0001', message = 'NOT_AUTHENTICATED';
  end if;

  select id into v_shop from shops where owner_id = v_uid;
  if v_shop is null then
    raise exception using errcode = 'P0001', message = 'NOT_FOUND';
  end if;

  if p_hours is null or jsonb_typeof(p_hours) <> 'array' then
    raise exception using errcode = 'P0001', message = 'INVALID_INPUT';
  end if;

  delete from business_hours where shop_id = v_shop;

  begin
    insert into business_hours (shop_id, weekday, open_time, close_time)
    select v_shop,
           (h ->> 'weekday')::int,
           (h ->> 'open_time')::time,
           (h ->> 'close_time')::time
      from jsonb_array_elements(p_hours) as h;
  exception
    when check_violation          -- weekday 範圍、:00／:30、結束晚於開始
      or exclusion_violation      -- 同一天時段重疊
      or not_null_violation       -- 缺欄位
      or invalid_text_representation
      or invalid_datetime_format
      or datetime_field_overflow
      or numeric_value_out_of_range then
    raise exception using errcode = 'P0001', message = 'INVALID_INPUT';
  end;

  return query
    select * from business_hours
     where shop_id = v_shop
     order by weekday, open_time;
end;
$$;

revoke execute on function public.save_business_hours(jsonb) from public, anon;
grant execute on function public.save_business_hours(jsonb) to authenticated;
