-- M3.2 Storage：shop-covers、avatars 的寫入權限（docs/03 §7.2）
begin;
create extension if not exists pgtap with schema extensions;
truncate public.profiles cascade;
select plan(14);

-- Storage 預設禁止直接以 SQL 刪除（要走 Storage API）；測試中開啟，才能驗證 RLS 的 delete policy
set local storage.allow_delete_query = 'true';

create function pg_temp.login(uid uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
end $$;
create function pg_temp.logout() returns void language plpgsql as $$
begin
  execute 'reset role';
  perform set_config('request.jwt.claims', '', true);
end $$;

-- c1 是店家擁有者，c2 是其他人
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000c1', 'owner@test.dev'),
  ('00000000-0000-0000-0000-0000000000c2', 'other@test.dev');
insert into public.shops (id, owner_id, name) values
  ('00000000-0000-0000-0000-00000000d001', '00000000-0000-0000-0000-0000000000c1', '小明理髮');

-- ── bucket 設定 ─────────────────────────────────────────────
select results_eq(
  $$select id, public, file_size_limit from storage.buckets
     where id in ('shop-covers', 'avatars') order by id$$,
  $$values ('avatars', true, 5242880::bigint), ('shop-covers', true, 5242880::bigint)$$,
  'both buckets are public with a 5 MB limit');

select is(
  (select allowed_mime_types from storage.buckets where id = 'shop-covers'),
  array['image/jpeg', 'image/png', 'image/webp'],
  'only jpeg, png and webp are allowed');

-- ── shop-covers ─────────────────────────────────────────────
select pg_temp.login('00000000-0000-0000-0000-0000000000c1');

select lives_ok(
  $$insert into storage.objects (bucket_id, name)
    values ('shop-covers', '00000000-0000-0000-0000-00000000d001/1.jpg')$$,
  'owner uploads a cover into own shop folder');

select lives_ok(
  $$update storage.objects set name = '00000000-0000-0000-0000-00000000d001/2.jpg'
     where name = '00000000-0000-0000-0000-00000000d001/1.jpg'$$,
  'owner updates own cover');

select throws_ok(
  $$insert into storage.objects (bucket_id, name)
    values ('shop-covers', '00000000-0000-0000-0000-00000000ffff/1.jpg')$$,
  '42501', null, 'cannot upload into a folder of a shop you do not own');

select throws_ok(
  $$insert into storage.objects (bucket_id, name) values ('shop-covers', 'not-a-uuid/1.jpg')$$,
  '42501', null, 'a malformed folder is rejected, not an error');

select throws_ok(
  $$insert into storage.objects (bucket_id, name) values ('shop-covers', '1.jpg')$$,
  '42501', null, 'cannot upload to the bucket root');

select pg_temp.login('00000000-0000-0000-0000-0000000000c2');

select throws_ok(
  $$insert into storage.objects (bucket_id, name)
    values ('shop-covers', '00000000-0000-0000-0000-00000000d001/evil.jpg')$$,
  '42501', null, 'others cannot upload into the owner''s shop folder');

update storage.objects set name = '00000000-0000-0000-0000-00000000d001/hijack.jpg'
 where bucket_id = 'shop-covers';
delete from storage.objects where bucket_id = 'shop-covers';

-- ── avatars ─────────────────────────────────────────────────
select lives_ok(
  $$insert into storage.objects (bucket_id, name)
    values ('avatars', '00000000-0000-0000-0000-0000000000c2/1.jpg')$$,
  'user uploads own avatar');

select throws_ok(
  $$insert into storage.objects (bucket_id, name)
    values ('avatars', '00000000-0000-0000-0000-0000000000c1/1.jpg')$$,
  '42501', null, 'cannot upload into someone else''s avatar folder');

select pg_temp.login('00000000-0000-0000-0000-0000000000c1');
delete from storage.objects where bucket_id = 'avatars';

select pg_temp.logout();

select is(
  (select name from storage.objects where bucket_id = 'shop-covers'),
  '00000000-0000-0000-0000-00000000d001/2.jpg',
  'others could neither rename nor delete the owner''s cover');

select is(
  (select count(*)::int from storage.objects where bucket_id = 'avatars'),
  1, 'others could not delete the user''s avatar');

-- ── 未登入 ──────────────────────────────────────────────────
set local role anon;
select throws_ok(
  $$insert into storage.objects (bucket_id, name)
    values ('avatars', '00000000-0000-0000-0000-0000000000c1/anon.jpg')$$,
  '42501', null, 'anonymous users cannot upload');
reset role;

-- 擁有者可以刪除自己的封面
select pg_temp.login('00000000-0000-0000-0000-0000000000c1');
delete from storage.objects where bucket_id = 'shop-covers';
select pg_temp.logout();
select is(
  (select count(*)::int from storage.objects where bucket_id = 'shop-covers'),
  0, 'owner deletes own cover');

select * from finish();
rollback;
