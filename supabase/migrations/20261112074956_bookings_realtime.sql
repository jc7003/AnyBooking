-- M4.11 預約列表即時更新（docs/02 §3.1）
-- Realtime 會套用 bookings 的 RLS：客人只收到自己的預約、店家只收到自己店的預約。
-- App 收到事件後重新查詢，不直接使用事件內容。
alter publication supabase_realtime add table public.bookings;
