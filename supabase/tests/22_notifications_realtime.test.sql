-- M5.7 notifications Realtime publication（docs/02 §3.1）
begin;
create extension if not exists pgtap with schema extensions;
select plan(2);

select ok(
  exists (select 1 from pg_publication_tables
           where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'notifications'),
  'notifications is published to supabase_realtime');
select ok(
  (select relrowsecurity from pg_class where oid = 'public.notifications'::regclass),
  'notifications has row level security enabled');

select * from finish();
rollback;
