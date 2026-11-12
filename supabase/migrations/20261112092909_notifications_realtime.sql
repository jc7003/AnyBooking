-- M5.7 通知中心即時更新（docs/02 §3.1、docs/07 §2.3）
-- Realtime 會套用 notifications 的 RLS：使用者只會收到自己的通知
alter publication supabase_realtime add table public.notifications;
