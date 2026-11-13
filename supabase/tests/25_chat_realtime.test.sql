-- M7.3 messages、conversations Realtime publication（docs/08 §1.3）
begin;
create extension if not exists pgtap with schema extensions;
select plan(4);

select ok(
  exists (select 1 from pg_publication_tables
           where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'messages'),
  'messages is published to supabase_realtime');
select ok(
  exists (select 1 from pg_publication_tables
           where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'conversations'),
  'conversations is published to supabase_realtime');
select ok((select relrowsecurity from pg_class where oid = 'public.messages'::regclass),
  'messages has row level security enabled');
select ok((select relrowsecurity from pg_class where oid = 'public.conversations'::regclass),
  'conversations has row level security enabled');

select * from finish();
rollback;
