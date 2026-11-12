-- M5.5／5.7 register_device、unregister_device、mark_notifications_read（docs/06 §6）
begin;
create extension if not exists pgtap with schema extensions;
truncate public.profiles cascade;
select plan(15);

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
create function pg_temp.owner_of(p_token text) returns text language sql security definer as $$
  select case user_id when '00000000-0000-0000-0000-0000000000f1' then 'a'
                      when '00000000-0000-0000-0000-0000000000f2' then 'b' end || ':' || platform
    from public.devices where fcm_token = p_token
$$;

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000f1', 'a@test.dev'),
  ('00000000-0000-0000-0000-0000000000f2', 'b@test.dev');

-- ── register_device ────────────────────────────────────────
select throws_ok($$select public.register_device('t1', 'android')$$, 'P0001', 'NOT_AUTHENTICATED', 'register: requires login');
select pg_temp.login('00000000-0000-0000-0000-0000000000f1');
select lives_ok($$select public.register_device('t1', 'android')$$, 'register: user registers a token');
select is(pg_temp.owner_of('t1'), 'a:android', 'register: token belongs to the caller');
select lives_ok($$select public.register_device('t1', 'android')$$, 'register: registering again is fine');
select throws_ok($$select public.register_device('t2', 'web')$$, 'P0001', 'INVALID_INPUT', 'register: platform must be ios or android');
select throws_ok($$select public.register_device('  ', 'ios')$$, 'P0001', 'INVALID_INPUT', 'register: empty token');
select pg_temp.login('00000000-0000-0000-0000-0000000000f2');
select public.register_device('t1', 'ios');
select is(pg_temp.owner_of('t1'), 'b:ios', 'register: same phone, other account → token moves to the new user');

-- ── unregister_device ──────────────────────────────────────
select pg_temp.login('00000000-0000-0000-0000-0000000000f1');
select public.unregister_device('t1');
select is(pg_temp.owner_of('t1'), 'b:ios', 'unregister: cannot remove someone else''s token');
select pg_temp.login('00000000-0000-0000-0000-0000000000f2');
select public.unregister_device('t1');
select is(pg_temp.owner_of('t1'), null, 'unregister: removes own token');

-- ── mark_notifications_read ────────────────────────────────
select pg_temp.logout();
insert into public.notifications (id, user_id, type, title, body, read_at) overriding system value values
  (1, '00000000-0000-0000-0000-0000000000f1', 'x', 'a1', '-', null),
  (2, '00000000-0000-0000-0000-0000000000f1', 'x', 'a2', '-', null),
  (3, '00000000-0000-0000-0000-0000000000f1', 'x', 'a3', '-', '2026-01-01'),
  (4, '00000000-0000-0000-0000-0000000000f2', 'x', 'b1', '-', null);
create function pg_temp.unread() returns text language sql security definer as $$
  select string_agg(title, ',' order by id) from public.notifications where read_at is null
$$;

select throws_ok($$select public.mark_notifications_read('{}')$$, 'P0001', 'NOT_AUTHENTICATED', 'mark read: requires login');
select pg_temp.login('00000000-0000-0000-0000-0000000000f1');
select public.mark_notifications_read(array[1, 4]::bigint[]);
select is(pg_temp.unread(), 'a2,b1', 'mark read: marks own listed ids, ignores others'' ids');
select public.mark_notifications_read('{}');
select is(pg_temp.unread(), 'b1', 'mark read: empty array marks all own notifications');
select is((select read_at from public.notifications where id = 3), '2026-01-01'::timestamptz,
  'mark read: already read keeps its original read_at');

select pg_temp.logout();
select ok(not has_function_privilege('anon', 'public.register_device(text, text)', 'execute'), 'anon cannot register devices');
select ok(has_function_privilege('authenticated', 'public.mark_notifications_read(bigint[])', 'execute'), 'authenticated can mark read');

select * from finish();
rollback;
