-- 本機開發用的假資料（M2.9）。`supabase db reset` 時自動載入，不會套用到雲端。
--
-- 登入帳號（密碼皆為 password123）：
--   店家  owner1@anybooking.test  阿哲理髮
--         owner2@anybooking.test  小美髮藝
--   客人  customer1@anybooking.test  王小明
--         customer2@anybooking.test  林小姐
--         customer3@anybooking.test  陳先生（尚未完成個人資料，display_name 為空）

-- ── 使用者（auth.users + identities，可直接以 Email 登入）──────
with u(id, email, name) as (values
  ('11111111-1111-1111-1111-000000000001'::uuid, 'owner1@anybooking.test',    '阿哲'),
  ('11111111-1111-1111-1111-000000000002'::uuid, 'owner2@anybooking.test',    '小美'),
  ('22222222-2222-2222-2222-000000000001'::uuid, 'customer1@anybooking.test', '王小明'),
  ('22222222-2222-2222-2222-000000000002'::uuid, 'customer2@anybooking.test', '林小姐'),
  ('22222222-2222-2222-2222-000000000003'::uuid, 'customer3@anybooking.test', null)
)
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
  confirmation_token, recovery_token, email_change_token_new, email_change
)
select
  '00000000-0000-0000-0000-000000000000', u.id, 'authenticated', 'authenticated', u.email,
  extensions.crypt('password123', extensions.gen_salt('bf')), now(),
  '{"provider": "email", "providers": ["email"]}',
  case when u.name is null then '{}'::jsonb else jsonb_build_object('name', u.name) end,
  now(), now(), '', '', '', ''
from u;

insert into auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
select gen_random_uuid(), id, id::text,
       jsonb_build_object('sub', id::text, 'email', email, 'email_verified', true),
       'email', now(), now(), now()
from auth.users
where email like '%@anybooking.test';

update public.profiles set phone = '0912000001' where id = '22222222-2222-2222-2222-000000000001';

-- ── 店家 ────────────────────────────────────────────────────
insert into public.shops (id, owner_id, name, description, address, phone, is_published) values
  ('33333333-3333-3333-3333-000000000001', '11111111-1111-1111-1111-000000000001',
   '阿哲理髮', '一人經營的男士理髮，歡迎預約。', '台北市大安區復興南路一段 100 號', '02-2700-0001', true),
  ('33333333-3333-3333-3333-000000000002', '11111111-1111-1111-1111-000000000002',
   '小美髮藝', '剪髮、染髮、燙髮。', '新北市板橋區文化路一段 200 號', '02-2900-0002', true);

-- 小美髮藝：不同的預約規則，方便測試
update public.shop_settings
   set buffer_minutes = 0, lead_time_mode = 'previous_day_at', lead_time_prev_day_at = '21:00',
       daily_limit_per_customer = 1, booking_window_months = 1
 where shop_id = '33333333-3333-3333-3333-000000000002';

-- ── 服務 ────────────────────────────────────────────────────
insert into public.services (shop_id, name, description, duration_minutes, price, sort_order, is_active) values
  ('33333333-3333-3333-3333-000000000001', '剪髮',       '含洗髮',       30,  400, 1, true),
  ('33333333-3333-3333-3333-000000000001', '剪髮＋修鬍', null,           60,  600, 2, true),
  ('33333333-3333-3333-3333-000000000001', '舊服務',     '已停用',       30,  300, 9, false),
  ('33333333-3333-3333-3333-000000000002', '女生剪髮',   null,           60,  800, 1, true),
  ('33333333-3333-3333-3333-000000000002', '染髮',       '價格依長度',  120, null, 2, true),
  ('33333333-3333-3333-3333-000000000002', '燙髮',       null,          180, 2500, 3, true);

-- ── 營業時間（ISO：1=週一 … 7=週日）──────────────────────────
-- 阿哲理髮：週二～週六 10:00–12:00、13:00–20:00（午休），週一、週日公休
insert into public.business_hours (shop_id, weekday, open_time, close_time)
select '33333333-3333-3333-3333-000000000001'::uuid, d, t.open_time, t.close_time
from generate_series(2, 6) d
cross join (values ('10:00'::time, '12:00'::time), ('13:00', '20:00')) t(open_time, close_time);

-- 小美髮藝：週一～週五 11:00–19:00，週六 10:00–17:00，週日公休
insert into public.business_hours (shop_id, weekday, open_time, close_time)
select '33333333-3333-3333-3333-000000000002'::uuid, d, '11:00'::time, '19:00'::time from generate_series(1, 5) d
union all
select '33333333-3333-3333-3333-000000000002', 6, '10:00', '17:00';

-- ── 推播（docs/06 §10）────────────────────────────────────────
-- notifications 的 trigger 經由 Docker 網路呼叫本機 Edge Function send-push；
-- 密鑰需與 supabase/functions/.env 的 PUSH_WEBHOOK_SECRET 相同（本機專用，不是真的密鑰）
select vault.create_secret('http://supabase_kong_anybooking:8000/functions/v1/send-push', 'send_push_url');
select vault.create_secret('local-push-secret', 'send_push_secret');
