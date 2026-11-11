-- M2.1 擴充套件與列舉（docs/03-database.md §1）

-- exclusion constraint（防止預約時段重疊）需要
create extension if not exists btree_gist with schema extensions;
-- 排程：逾時失效、標記完成、提醒（docs/06 §9）
create extension if not exists pg_cron with schema pg_catalog;
-- Database Webhook → Edge Function 需要
create extension if not exists pg_net with schema extensions;

create type public.booking_status as enum (
  'pending',     -- 待確認
  'confirmed',   -- 已確認
  'rejected',    -- 已拒絕（店家）
  'expired',     -- 已失效（逾時未確認）
  'cancelled',   -- 已取消
  'completed',   -- 已完成
  'no_show'      -- 未到場
);

create type public.actor_type as enum ('customer', 'merchant', 'system');

create type public.lead_time_mode as enum (
  'minutes_before',   -- 開始前 N 分鐘
  'previous_day_at'   -- 前一天 HH:mm 前
);

create type public.message_kind as enum ('text', 'system');
