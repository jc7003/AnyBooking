-- M4.3 月曆用：某月每一天的 day_status（docs/05 §1）
-- 逐日呼叫 _available_slots，確保與 get_available_slots 的判斷完全一致

create function public._available_dates(
  p_shop_id uuid, p_service_id uuid, p_month date, p_caller uuid, p_now timestamptz
)
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(
           jsonb_agg(jsonb_build_object('date', d::date,
                                        'day_status', r->>'day_status')
                     order by d),
           '[]'::jsonb)
    from generate_series(date_trunc('month', p_month)::date,
                         (date_trunc('month', p_month) + interval '1 month - 1 day')::date,
                         interval '1 day') d
   cross join lateral (
     select _available_slots(p_shop_id, p_service_id, d::date, p_caller, p_now) as r
   ) x
$$;

create function public.get_available_dates(p_shop_id uuid, p_service_id uuid, p_month date)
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
  if p_month is null then
    raise exception using errcode = 'P0001', message = 'INVALID_INPUT';
  end if;
  return _available_dates(p_shop_id, p_service_id, p_month, auth.uid(), now());
end;
$$;

revoke execute on function public._available_dates(uuid, uuid, date, uuid, timestamptz) from public, anon, authenticated;
revoke execute on function public.get_available_dates(uuid, uuid, date) from public, anon;
grant execute on function public.get_available_dates(uuid, uuid, date) to authenticated;
