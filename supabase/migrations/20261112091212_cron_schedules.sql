-- M5.3 pg_cron 排程（docs/06 §9）。pg_cron 以 UTC 計時。
-- 排程只負責呼叫 5.2 的函式；以 postgres 身分執行。

select cron.schedule('expire_pending_bookings',    '* * * * *',   $$select public.expire_pending_bookings()$$);
select cron.schedule('complete_finished_bookings', '*/5 * * * *', $$select public.complete_finished_bookings()$$);
select cron.schedule('notify_expiring_soon',       '*/5 * * * *', $$select public.notify_expiring_soon()$$);
select cron.schedule('send_reminders',             '*/5 * * * *', $$select public.send_reminders()$$);
-- 台北 03:00
select cron.schedule('cleanup_old_notifications',  '0 19 * * *',  $$select public.cleanup_old_notifications()$$);
