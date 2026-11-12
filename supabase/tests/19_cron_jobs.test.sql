-- M5.3 pg_cron 排程（docs/06 §9）
begin;
create extension if not exists pgtap with schema extensions;
select plan(1);

select results_eq(
  $$select jobname::text, schedule::text, command::text, active from cron.job order by jobname$$,
  $$values
    ('cleanup_old_notifications',  '0 19 * * *',  'select public.cleanup_old_notifications()',  true),
    ('complete_finished_bookings', '*/5 * * * *', 'select public.complete_finished_bookings()', true),
    ('expire_pending_bookings',    '* * * * *',   'select public.expire_pending_bookings()',    true),
    ('notify_expiring_soon',       '*/5 * * * *', 'select public.notify_expiring_soon()',       true),
    ('send_reminders',             '*/5 * * * *', 'select public.send_reminders()',             true)$$,
  'cron jobs are scheduled as in docs/06 §9');

select * from finish();
rollback;
