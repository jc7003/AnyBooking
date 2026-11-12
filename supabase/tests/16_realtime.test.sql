-- M4.11 Realtime publication（docs/02 §3.1）
begin;
create extension if not exists pgtap with schema extensions;
select plan(2);

select ok(
  exists (select 1 from pg_publication_tables
           where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'bookings'),
  'bookings is published to supabase_realtime');

-- Realtime 依 RLS 過濾，所以表必須啟用 RLS
select ok(
  (select relrowsecurity from pg_class where oid = 'public.bookings'::regclass),
  'bookings has row level security enabled');

select * from finish();
rollback;
