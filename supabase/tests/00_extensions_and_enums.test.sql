-- M2.1 擴充套件與列舉（docs/03-database.md §1）
begin;
create extension if not exists pgtap with schema extensions;
select plan(7);

select has_extension('btree_gist', 'btree_gist is installed');
select has_extension('pg_cron', 'pg_cron is installed');
select has_extension('pg_net', 'pg_net is installed');

select enum_has_labels('public', 'booking_status',
  array['pending', 'confirmed', 'rejected', 'expired', 'cancelled', 'completed', 'no_show'],
  'booking_status labels and order');
select enum_has_labels('public', 'actor_type',
  array['customer', 'merchant', 'system'],
  'actor_type labels');
select enum_has_labels('public', 'lead_time_mode',
  array['minutes_before', 'previous_day_at'],
  'lead_time_mode labels');
select enum_has_labels('public', 'message_kind',
  array['text', 'system'],
  'message_kind labels');

select * from finish();
rollback;
