-- M5.4 notifications INSERT → pg_net 呼叫 send-push（docs/06 §10）
begin;
create extension if not exists pgtap with schema extensions;
truncate public.profiles cascade;
select plan(5);

insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000c1', 'x@test.dev');
delete from vault.secrets where name in ('send_push_url', 'send_push_secret');
create temp table q0 as select coalesce(max(id), 0) as id from net.http_request_queue;

insert into public.notifications (user_id, type, title, body)
values ('00000000-0000-0000-0000-0000000000c1', 'booking_confirmed', '預約已確認', 'A');
select is((select count(*)::int from net.http_request_queue where id > (select id from q0)), 0,
  'no request when the vault secrets are not set');

select vault.create_secret('http://push.test/functions/v1/send-push', 'send_push_url');
select vault.create_secret('s3cret', 'send_push_secret');
insert into public.notifications (user_id, type, title, body, data)
values ('00000000-0000-0000-0000-0000000000c1', 'booking_confirmed', '預約已確認', 'B', '{"route": "/bookings/1"}');

select is((select count(*)::int from net.http_request_queue where id > (select id from q0)), 1,
  'one request per inserted notification');
select is((select url from net.http_request_queue where id > (select id from q0)),
  'http://push.test/functions/v1/send-push', 'posts to send_push_url');
select is((select headers ->> 'x-webhook-secret' from net.http_request_queue where id > (select id from q0)),
  's3cret', 'sends the shared secret header');
select is((select convert_from(body, 'utf8')::jsonb #>> '{record,body}' from net.http_request_queue where id > (select id from q0)),
  'B', 'body carries the notification record like a database webhook');

select * from finish();
rollback;
