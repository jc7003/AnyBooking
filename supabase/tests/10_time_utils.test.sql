-- M4.1 時間工具（docs/03 §8）
begin;
create extension if not exists pgtap with schema extensions;
select plan(11);

-- ceil_to_30min
select is(public.ceil_to_30min('2026-11-13 10:40+08'), '2026-11-13 11:00+08'::timestamptz, '10:40 → 11:00');
select is(public.ceil_to_30min('2026-11-13 11:00+08'), '2026-11-13 11:00+08'::timestamptz, '11:00 stays 11:00');
select is(public.ceil_to_30min('2026-11-13 11:00:00.000001+08'), '2026-11-13 11:30+08'::timestamptz, 'just after 11:00 → 11:30');
select is(public.ceil_to_30min('2026-11-13 10:30+08'), '2026-11-13 10:30+08'::timestamptz, '10:30 stays 10:30');
select is(public.ceil_to_30min('2026-11-13 23:50+08'), '2026-11-14 00:00+08'::timestamptz, 'crosses midnight');
-- docs/01 §3.1 的範例：結束 + 緩衝
select is(public.ceil_to_30min(timestamptz '2026-11-13 10:30+08' + interval '10 minutes'),
          '2026-11-13 11:00+08'::timestamptz, '30 min cut + 10 min buffer from 10:00 → blocked until 11:00');
select is(public.ceil_to_30min(timestamptz '2026-11-13 11:00+08' + interval '10 minutes'),
          '2026-11-13 11:30+08'::timestamptz, '60 min cut + 10 min buffer from 10:00 → blocked until 11:30');

-- local_to_ts / local_date
select is(public.local_to_ts('2026-11-13', '10:00', 'Asia/Taipei'), '2026-11-13 02:00+00'::timestamptz,
          'Taipei 10:00 is 02:00 UTC');
select is(public.local_to_ts('2026-11-13', '24:00', 'Asia/Taipei'), '2026-11-14 00:00+08'::timestamptz,
          '24:00 is the next midnight');
select is(public.local_date('2026-11-12 16:00+00', 'Asia/Taipei'), '2026-11-13'::date,
          '16:00 UTC is already the next day in Taipei');
select is(public.local_date('2026-11-12 15:59:59+00', 'Asia/Taipei'), '2026-11-12'::date,
          '15:59:59 UTC is still the same day in Taipei');

select * from finish();
rollback;
