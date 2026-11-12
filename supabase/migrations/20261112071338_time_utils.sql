-- M4.1 時間工具（docs/03 §8）

-- 向上取整到 30 分鐘（以 UTC 2000-01-01 00:00 為基準；整點時差的時區結果相同）
-- 例：10:40 → 11:00；11:00 → 11:00；11:00:00.000001 → 11:30
create function public.ceil_to_30min(ts timestamptz)
returns timestamptz
language sql
immutable
parallel safe
set search_path = ''
as $$
  select date_bin('30 minutes', ts - interval '1 microsecond', timestamptz '2000-01-01 00:00:00+00')
         + interval '30 minutes'
$$;

-- 店家時區的「日期 + 時間」→ timestamptz。
-- time 可為 24:00（= 隔天 00:00），用於營業到午夜的時段。
create function public.local_to_ts(p_date date, p_time time, p_tz text)
returns timestamptz
language sql
stable
parallel safe
set search_path = ''
as $$
  select (p_date + p_time) at time zone p_tz
$$;

-- timestamptz 在店家時區的日期
create function public.local_date(p_ts timestamptz, p_tz text)
returns date
language sql
stable
parallel safe
set search_path = ''
as $$
  select (p_ts at time zone p_tz)::date
$$;
