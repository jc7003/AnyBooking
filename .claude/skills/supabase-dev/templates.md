# Supabase 範例（supabase-dev）

以下都是專案中**已套用、測試通過**的真實程式，照抄結構、換成新功能的名稱即可。

## 1. 資料表 + RLS + GRANT

來源：`supabase/migrations/20261111143629_services_hours_time_off.sql`。

重點：
- `enable row level security` 與 policy 在同一個 migration
- 先 `revoke all`，再依動作 grant 欄位
- 判斷擁有者用 `is_shop_owner`

```sql
create table public.services (
  id               uuid primary key default gen_random_uuid(),
  shop_id          uuid not null references public.shops(id) on delete cascade,
  name             text not null,
  description      text,
  duration_minutes int  not null check (duration_minutes > 0
                                        and duration_minutes <= 480
                                        and duration_minutes % 30 = 0),
  price            int  check (price >= 0),          -- 新台幣，null = 不顯示
  is_active        boolean not null default true,
  sort_order       int not null default 0,
  created_at       timestamptz not null default now()
);
create index on public.services (shop_id, sort_order);

-- ── RLS：services（docs/03 §7）───────────────────────────────
alter table public.services enable row level security;

create policy "services: read active of published shops, owner reads all"
  on public.services for select
  to anon, authenticated
  using (
    (is_active and exists (select 1 from public.shops s where s.id = shop_id and s.is_published))
    or public.is_shop_owner(shop_id)
  );
create policy "services: owner inserts" on public.services for insert
  to authenticated with check (public.is_shop_owner(shop_id));
create policy "services: owner updates" on public.services for update
  to authenticated using (public.is_shop_owner(shop_id)) with check (public.is_shop_owner(shop_id));
create policy "services: owner deletes" on public.services for delete
  to authenticated using (public.is_shop_owner(shop_id));

revoke all on public.services from anon, authenticated;
grant select on public.services to anon, authenticated;
grant insert (shop_id, name, description, duration_minutes, price, is_active, sort_order)
  on public.services to authenticated;
grant update (name, description, duration_minutes, price, is_active, sort_order)
  on public.services to authenticated;
grant delete on public.services to authenticated;
```

## 2. RPC（內部函式 + 公開函式 + 權限）

來源：`supabase/migrations/20261120150348_hide_conversation.sql`。

重點：
- `_hide_conversation` 由參數接收 `p_caller` 與 `p_now`
- `hide_conversation` 檢查 `auth.uid()` 後轉呼叫
- 最後三行處理權限

```sql
-- 移除對話（docs/06 §4 hide_conversation、docs/08 §1.8）
-- 一般對話只隱藏自己這一方；對方已刪除帳號時刪除整個對話（訊息隨之刪除）

alter table public.conversations
  add column customer_hidden_at timestamptz,
  add column merchant_hidden_at timestamptz;

create function public._hide_conversation(
  p_conversation_id uuid, p_caller uuid, p_now timestamptz
)
returns text
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_role actor_type;
begin
  -- 不是參與者 → NOT_FOUND；同時鎖住對話
  v_role := _conversation_role(p_conversation_id, p_caller);

  if exists (select 1 from conversations
              where id = p_conversation_id and party_deleted_at is not null) then
    delete from conversations where id = p_conversation_id;
    return 'deleted';
  end if;

  -- 隱藏前的訊息一併視為已讀，重新出現時只有新訊息算未讀
  if v_role = 'customer' then
    update conversations
       set customer_hidden_at = p_now, customer_last_read_at = p_now
     where id = p_conversation_id;
  else
    update conversations
       set merchant_hidden_at = p_now, merchant_last_read_at = p_now
     where id = p_conversation_id;
  end if;
  return 'hidden';
end;
$$;

create function public.hide_conversation(p_conversation_id uuid)
returns text
language plpgsql
volatile
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    raise exception using errcode = 'P0001', message = 'NOT_AUTHENTICATED';
  end if;
  return _hide_conversation(p_conversation_id, auth.uid(), now());
end;
$$;

revoke execute on function public._hide_conversation(uuid, uuid, timestamptz) from public, anon, authenticated;
revoke execute on function public.hide_conversation(uuid) from public, anon;
grant execute on function public.hide_conversation(uuid) to authenticated;
```

## 3. pgTAP 測試

來源：`supabase/tests/28_hide_conversation.test.sql`。

重點：
- `pg_temp.login`／`logout` 用來測 RLS 與公開函式
- `pg_temp.hide` 把錯誤碼轉成回傳值
- 依序測權限 → 錯誤 → 正常流程 → 資料變化 → 公開函式

```sql
-- 移除對話 hide_conversation（docs/06 §4、docs/08 §1.8）
begin;
create extension if not exists pgtap with schema extensions;
truncate public.profiles cascade;
select plan(16);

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

-- o = 店家老闆、c = 客人、y = 無關的人
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'owner@test.dev'),
  ('00000000-0000-0000-0000-0000000000c1', 'c@test.dev'),
  ('00000000-0000-0000-0000-0000000000c2', 'y@test.dev');
insert into public.shops (id, owner_id, name, is_published) values
  ('00000000-0000-0000-0000-00000000aa01', '00000000-0000-0000-0000-0000000000a1', '阿哲理髮', true);
-- cc01：一般對話；cc02：對方（客人 y）已刪除帳號
insert into public.conversations (id, shop_id, customer_id) values
  ('00000000-0000-0000-0000-00000000cc01', '00000000-0000-0000-0000-00000000aa01', '00000000-0000-0000-0000-0000000000c1'),
  ('00000000-0000-0000-0000-00000000cc02', '00000000-0000-0000-0000-00000000aa01', '00000000-0000-0000-0000-0000000000c2');
select public._send_message('00000000-0000-0000-0000-00000000cc01', '你好', '00000000-0000-0000-0000-0000000000c1',
                            '2026-11-20 09:00+08');
select public._send_message('00000000-0000-0000-0000-00000000cc02', '再見', '00000000-0000-0000-0000-0000000000c2',
                            '2026-11-20 09:00+08');
update public.conversations set party_deleted_at = '2026-11-20 10:00+08'
 where id = '00000000-0000-0000-0000-00000000cc02';

-- 執行，回傳結果或錯誤碼
create function pg_temp.hide(p_caller uuid, p_conv uuid, p_at timestamptz default '2026-11-20 12:00+08')
returns text language plpgsql as $$
begin
  return public._hide_conversation(p_conv, p_caller, p_at);
exception when sqlstate 'P0001' then
  return sqlerrm;
end $$;

-- ── 權限 ─────────────────────────────────────────────────────
select ok(not has_function_privilege('authenticated', 'public._hide_conversation(uuid, uuid, timestamptz)', 'execute'),
          'internal function is not callable by the app');
select ok(has_function_privilege('authenticated', 'public.hide_conversation(uuid)', 'execute'),
          'authenticated can call hide_conversation');
select ok(not has_function_privilege('anon', 'public.hide_conversation(uuid)', 'execute'),
          'anon cannot call hide_conversation');

-- ── 一般對話：只隱藏自己這一方 ─────────────────────────────────
select is(pg_temp.hide('00000000-0000-0000-0000-0000000000c2', '00000000-0000-0000-0000-00000000cc01'),
          'NOT_FOUND', 'non participant gets NOT_FOUND');
select is(pg_temp.hide('00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-00000000cc01'),
          'hidden', 'customer hides the conversation');
select ok((select customer_hidden_at = '2026-11-20 12:00+08' and customer_last_read_at = '2026-11-20 12:00+08'
                  and merchant_hidden_at is null
             from public.conversations where id = '00000000-0000-0000-0000-00000000cc01'),
          'only the customer side is hidden and marked read');
select is((select count(*)::int from public.messages where conversation_id = '00000000-0000-0000-0000-00000000cc01'),
          1, 'messages kept');
select is(pg_temp.hide('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-00000000cc01'),
          'hidden', 'shop owner hides the conversation');
select ok((select merchant_hidden_at = '2026-11-20 12:00+08'
             from public.conversations where id = '00000000-0000-0000-0000-00000000cc01'),
          'merchant side hidden');
select is(pg_temp.hide('00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-00000000cc01',
                       '2026-11-20 13:00+08'),
          'hidden', 'hiding again is fine');

-- 隱藏後有新訊息：last_message_at 晚於隱藏時間（App 依此重新顯示）
select public._send_message('00000000-0000-0000-0000-00000000cc01', '在嗎', '00000000-0000-0000-0000-0000000000a1',
                            '2026-11-20 14:00+08');
select ok((select last_message_at > customer_hidden_at
             from public.conversations where id = '00000000-0000-0000-0000-00000000cc01'),
          'new message after hiding makes it visible again');

-- ── 對方已刪除帳號：刪除整個對話 ───────────────────────────────
select is(pg_temp.hide('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-00000000cc02'),
          'deleted', 'conversation with a deleted account is deleted');
select is((select count(*)::int from public.conversations where id = '00000000-0000-0000-0000-00000000cc02'),
          0, 'conversation row removed');
select is((select count(*)::int from public.messages where conversation_id = '00000000-0000-0000-0000-00000000cc02'),
          0, 'its messages removed');

-- ── 公開函式 ─────────────────────────────────────────────────
select throws_ok($$ select public.hide_conversation('00000000-0000-0000-0000-00000000cc01') $$,
                 'P0001', 'NOT_AUTHENTICATED', 'not logged in');
select pg_temp.login('00000000-0000-0000-0000-0000000000c1');
select is(public.hide_conversation('00000000-0000-0000-0000-00000000cc01'), 'hidden', 'public wrapper hides for the caller');
select pg_temp.logout();

select * from finish();
rollback;
```
