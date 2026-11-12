-- M3.2 Storage：店家封面、大頭貼（docs/03 §7.2）
-- 兩個公開 bucket：讀取不需權限（以公開網址顯示），寫入只限自己的資料夾。

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
  ('shop-covers', 'shop-covers', true, 5242880, array['image/jpeg', 'image/png', 'image/webp']),
  ('avatars',     'avatars',     true, 5242880, array['image/jpeg', 'image/png', 'image/webp']);

-- 路徑第一層資料夾是否為呼叫者擁有的店家 id（shop-covers/<shop_id>/...）。
-- 以文字比對，路徑不是合法 uuid 時直接回傳 false，不會出錯。
create function public.owns_shop_folder(p_object_name text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.shops
    where id::text = (storage.foldername(p_object_name))[1]
      and owner_id = (select auth.uid())
  );
$$;

revoke execute on function public.owns_shop_folder(text) from public, anon;
grant execute on function public.owns_shop_folder(text) to authenticated;

-- ── shop-covers：店家擁有者寫入自己店家的資料夾 ──────────────
-- select 也要給擁有者：Storage API 的覆寫與刪除需要先讀到該檔案
create policy "shop-covers: owner reads own folder"
  on storage.objects for select
  to authenticated
  using (bucket_id = 'shop-covers' and public.owns_shop_folder(name));

create policy "shop-covers: owner uploads"
  on storage.objects for insert
  to authenticated
  with check (bucket_id = 'shop-covers' and public.owns_shop_folder(name));

create policy "shop-covers: owner updates"
  on storage.objects for update
  to authenticated
  using (bucket_id = 'shop-covers' and public.owns_shop_folder(name))
  with check (bucket_id = 'shop-covers' and public.owns_shop_folder(name));

create policy "shop-covers: owner deletes"
  on storage.objects for delete
  to authenticated
  using (bucket_id = 'shop-covers' and public.owns_shop_folder(name));

-- ── avatars：本人寫入 avatars/<自己的 uid>/ ──────────────────
create policy "avatars: user reads own folder"
  on storage.objects for select
  to authenticated
  using (bucket_id = 'avatars'
         and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "avatars: user uploads"
  on storage.objects for insert
  to authenticated
  with check (bucket_id = 'avatars'
              and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "avatars: user updates"
  on storage.objects for update
  to authenticated
  using (bucket_id = 'avatars'
         and (storage.foldername(name))[1] = (select auth.uid())::text)
  with check (bucket_id = 'avatars'
              and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "avatars: user deletes"
  on storage.objects for delete
  to authenticated
  using (bucket_id = 'avatars'
         and (storage.foldername(name))[1] = (select auth.uid())::text);
