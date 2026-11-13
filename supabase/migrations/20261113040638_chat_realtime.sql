-- M7.3 對話的即時更新（docs/08 §1.3）
-- Realtime 會套用 RLS：只會收到自己參與的對話與訊息
alter publication supabase_realtime add table public.messages;
alter publication supabase_realtime add table public.conversations;
