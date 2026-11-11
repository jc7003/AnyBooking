-- M2.8 跨表的權限規則（docs/03-database.md §7）
-- 各表「只涉及本表」的 RLS 已在建立該表的 migration 中加上

-- ── public_profiles ─────────────────────────────────────────
-- profiles 只開放本人讀取；與自己「有預約或對話關係」的人，只能看到名稱與大頭貼。
-- 不直接開放 profiles 整張表，避免手機號碼外洩。
--
-- 這個 view 以擁有者權限執行（security_invoker = false），因此能讀到別人的 profile，
-- 存取範圍完全由下方 where 條件控制：
--   1. 自己
--   2. 我是客人、對方是我預約過／對話過的店家擁有者
--   3. 我是店家擁有者、對方是預約過／對話過我店的客人
create view public.public_profiles
with (security_invoker = false)
as
select p.id, p.display_name, p.avatar_path
from public.profiles p
where p.id = (select auth.uid())
   or exists (
     select 1
     from public.shops s
     where (
       -- 我是客人，對方是店家
       s.owner_id = p.id
       and (
         exists (select 1 from public.bookings b
                 where b.shop_id = s.id and b.customer_id = (select auth.uid()))
         or exists (select 1 from public.conversations c
                    where c.shop_id = s.id and c.customer_id = (select auth.uid()))
       )
     ) or (
       -- 我是店家，對方是客人
       s.owner_id = (select auth.uid())
       and (
         exists (select 1 from public.bookings b
                 where b.shop_id = s.id and b.customer_id = p.id)
         or exists (select 1 from public.conversations c
                    where c.shop_id = s.id and c.customer_id = p.id)
       )
     )
   );

revoke all on public.public_profiles from anon, authenticated;
grant select on public.public_profiles to authenticated;
