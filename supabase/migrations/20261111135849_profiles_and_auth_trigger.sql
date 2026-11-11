-- M2.2 profiles + 註冊時自動建立（docs/03-database.md §2、docs/06 §8）

create table public.profiles (
  -- = auth.users.id。刻意不加 FK cascade：刪除帳號時 auth 使用者會被刪除，
  -- 但匿名化的 profile 要保留，歷史預約與對話才不會斷掉
  id           uuid primary key,
  -- 註冊時帶入 Google/Apple 名稱，沒有則為 ''；'' 表示尚未完成 S03 建立個人資料
  display_name text not null,
  avatar_path  text,          -- Storage 路徑
  phone        text,
  created_at   timestamptz not null default now(),
  deleted_at   timestamptz    -- 刪除帳號時做匿名化
);

-- ── RLS（docs/03 §7）──────────────────────────────────────────
-- 只涉及本表的規則；「與自己有預約／對話關係的人」走 public_profiles view（M2.8）
alter table public.profiles enable row level security;

create policy "profiles: read own"
  on public.profiles for select
  to authenticated
  using (id = (select auth.uid()));

create policy "profiles: update own"
  on public.profiles for update
  to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- 沒有 INSERT / DELETE policy：只能由下方 trigger 建立，不能刪除

-- 欄位層級：本人只能改這三個欄位（不能改 id、created_at、deleted_at）
revoke all on public.profiles from anon, authenticated;
grant select on public.profiles to authenticated;
grant update (display_name, avatar_path, phone) on public.profiles to authenticated;

-- ── 註冊時建立 profile ───────────────────────────────────────
create function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, display_name)
  values (
    new.id,
    coalesce(
      nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''),
      nullif(trim(new.raw_user_meta_data ->> 'name'), ''),
      ''
    )
  );
  return new;
end;
$$;

-- trigger 函式不給 App 直接呼叫
revoke execute on function public.handle_new_user() from public, anon, authenticated;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();
