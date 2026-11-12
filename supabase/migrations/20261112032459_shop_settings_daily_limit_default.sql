-- 每位客人每日上限預設 1 次（docs/01 §2.3、docs/03 §2）。
-- 只影響之後建立的店家；已存在的設定不變。
alter table public.shop_settings
  alter column daily_limit_per_customer set default 1;
