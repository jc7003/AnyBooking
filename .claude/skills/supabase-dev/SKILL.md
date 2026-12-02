---
name: supabase-dev
description: AnyBooking 後端（/supabase）的規則與寫法：migration、資料表與 RLS、RPC、錯誤碼、時間、pgTAP 測試、pg_cron、Realtime、Edge Function、CLI 與雲端部署。新增或修改 /supabase 底下任何檔案、或執行 supabase CLI 之前必須使用。
---

# AnyBooking Supabase 規則

規則的依據：`docs/02-architecture.md §2`（分工）、`docs/03-database.md`（資料表）、`docs/04`（預約狀態）、`docs/05`（時段演算法）、`docs/06-backend-functions.md`（RPC、錯誤碼、cron、Edge Function）。與 docs 不一致時以 docs 為準，並停下來詢問。

**要改資料表結構 → 先更新 `docs/03`；要改 RPC 規格 → 先更新 `docs/06`**（獨立 docs commit），再寫 migration。

完整範例（資料表 + RLS、RPC、pgTAP 測試）在同資料夾的 `templates.md`，需要時再讀。

## 1. Migration

- **只新增，不修改已套用的 migration 檔**。要修正就寫一個新的 migration
- 建立：`supabase migration new <snake_case_name> </dev/null`（一個 migration 只做一件事，例如一張表、一個 RPC）
- 檔案開頭用 `--` 註解寫用途與對應的 docs 章節，例如 `-- 移除對話（docs/06 §5 hide_conversation、docs/08 §1.8）`
- 物件一律寫 schema：`public.xxx`
- 改完：`supabase db reset </dev/null`（重跑全部 migration + `seed.sql`）→ `supabase test db </dev/null`

## 2. 資料表與 RLS

- **每張新表都要 `enable row level security`，並同時加上 policy**
- policy 名稱格式：`"<表>: <誰> <做什麼>"`，例如 `"services: owner updates"`；判斷店家擁有者用 `public.is_shop_owner(shop_id)`
- 權限分兩層，兩層都要寫：
  1. **GRANT**（欄位層級）：先 `revoke all on public.x from anon, authenticated;`，再只 grant 需要的動作與欄位，例如 `grant update (name, price) on public.x to authenticated;`
  2. **RLS policy**（列層級）：限制能讀寫哪幾列
- **`bookings`、`time_off`、`messages`（系統訊息）、`notifications` 這幾張表 App 不能直接 INSERT／UPDATE／DELETE**，一律經由 RPC 或 trigger
- 新增查詢或 policy 時想一下：**另一個使用者能不能透過它讀到不該看的資料？**（例如電話只有本人看得到；別人只能看 `public_profiles` 的 id、名稱、大頭貼）
- 要讓 App 即時更新的表：`alter publication supabase_realtime add table public.x;`（Realtime 也遵守 RLS）

## 3. RPC

- 有商業規則的寫入**只能**經由 RPC（`docs/02 §2`）
- **兩層函式**：
  - 內部函式 `public._name(p_..., p_caller uuid, p_now timestamptz)`：真正的邏輯，呼叫者與現在時間由參數傳入，測試可以注入
  - 公開函式 `public.name(p_...)`：開頭檢查 `auth.uid()`，未登入丟 `NOT_AUTHENTICATED`，再呼叫 `_name(..., auth.uid(), now())`
- 兩者都是 `language plpgsql`、`security definer`、`set search_path = public`
- 權限（每個 RPC 都要）：
  ```sql
  revoke execute on function public._name(uuid, uuid, timestamptz) from public, anon, authenticated;
  revoke execute on function public.name(uuid) from public, anon;
  grant execute on function public.name(uuid) to authenticated;
  ```
- 改變預約狀態：`select ... for update` 鎖定 → 檢查狀態 → 更新 → 寫入 `booking_events`（通知與系統訊息由 trigger 產生，RPC 不直接寫 `notifications`）
- 參數名一律 `p_xxx`；回傳資料表列、`jsonb`、`text` 或 `void`，依 `docs/06` 的規格
- 對話相關：用 `_conversation_role(p_conversation_id, p_caller)` 鎖住對話並取得角色（不是參與者會丟 `NOT_FOUND`）

## 4. 錯誤碼

- 一律 `raise exception using errcode = 'P0001', message = '<錯誤碼>';`
- 錯誤碼**只能用 `docs/06 §1` 表中的**，不要自創。需要新的錯誤碼：先改 `docs/06 §1`，App 端也要加（`AppErrorCode`、`error_messages.dart`、arb）
- 無權限看到的資料回 `NOT_FOUND`（不透露存在與否）；有權限但不允許的操作回 `NOT_ALLOWED`

## 5. 時間與區間

- 時間一律 `timestamptz`；「日期」以**店家時區**計算（`shops.timezone`），參數型別 `date`
- 區間一律**左閉右開 `[start, end)`**；重疊判斷用 `tstzrange(start, end, '[)')` 與 `&&`
- 時段對齊 30 分鐘格線；重複預約由 exclusion constraint 擋下（`docs/05`）
- 內部函式接受 `p_now timestamptz`（排程函式寫 `p_now timestamptz default now()`），**不在邏輯裡直接呼叫 `now()`**

## 6. pgTAP 測試（`supabase/tests/`）

- **RPC 與 RLS 一定要有測試**
- 檔名：`NN_<主題>.test.sql`，編號接續最後一個
- 固定結構：`begin;` → `create extension if not exists pgtap with schema extensions;` → `truncate public.profiles cascade;` → `select plan(N);` → … → `select * from finish();` → `rollback;`
- 輔助函式放在 `pg_temp`：
  - `pg_temp.login(uid)`／`pg_temp.logout()`：設定 `request.jwt.claims` 與 `set local role authenticated`，用來測 RLS 與公開函式
  - 包一層呼叫內部函式、`exception when sqlstate 'P0001' then return sqlerrm;`，錯誤碼就能直接用 `is()` 比對
- UUID 用好讀的固定值：`…0000a1` 店家老闆、`…0000c1` 客人、`…aa01` 店家、`…cc01` 對話；開頭註解寫清楚每個代表誰
- 時間用台北時間字面值，例如 `'2026-11-20 12:00+08'`
- 每個 RPC 至少測：**權限**（內部函式 App 不能呼叫、anon 不能呼叫公開函式）、未登入 `NOT_AUTHENTICATED`、非參與者或無權限、正常流程、每個錯誤碼、資料庫的實際變化
- 時段與預約邏輯：`docs/05-slot-algorithm.md §3` 的**每個案例都要有測試，名稱標上案例編號**（例如 `'B3: ...'`）
- 測試描述用英文
- 執行：`supabase test db </dev/null`；單檔：`supabase test db supabase/tests/<file>.sql </dev/null`
- `plan(N)` 要等於實際的斷言數量；數錯時 pgTAP 會報錯，照訊息修正

## 7. pg_cron 排程

- 每個排程都是一個 SQL 函式：`public.xxx(p_now timestamptz default now()) returns int`（回傳處理筆數），只給 pg_cron 呼叫，revoke 掉 App 的執行權限
- 處理時用 `for update skip locked`，避免與 RPC 互相等待；事件的 `actor = 'system'`
- 排程：`select cron.schedule('<name>', '<cron>', $$select public.xxx()$$);`；pg_cron 用 **UTC** 計時（台北 03:00 = `0 19 * * *`）
- 測試時直接呼叫函式並傳入 `p_now`

## 8. Edge Function（`supabase/functions/<name>/`，TypeScript／Deno）

- 只用在呼叫外部服務（FCM）或需要 service role 的操作（刪除帳號）
- `config.toml` 的 `[functions.<name>]` 設定 `verify_jwt`：資料庫 trigger 呼叫的用共享密鑰 header（`send-push`），App 呼叫的開啟 JWT 驗證（`delete-account`）
- 密鑰只放在 Supabase secrets（`supabase secrets set`）或 Vault，**不寫進程式或 migration**；service role key 只能出現在 Edge Function
- 錯誤回應格式：`{"error": "<錯誤碼>"}`，錯誤碼同 `docs/06 §1`

## 9. CLI 與雲端

- **所有 supabase CLI 指令都加 `</dev/null`**，否則可能卡住等待輸入
- 本機：`supabase start`（需要 Docker）、`supabase db reset`、`supabase test db`；本機測試帳號見 `supabase/seed.sql`
- **雲端操作一律先問過使用者**：`supabase db push --linked`、`supabase functions deploy <name>`、`supabase secrets set`、Management API 設定變更
- 用 MCP 對雲端執行 SQL 時只做查詢（`select`），不直接改資料或結構；結構變更一律走 migration
- 不在對話中印出密鑰；需要密鑰時，請使用者自己在終端機或 Dashboard 輸入

## 完成前

```bash
supabase db reset </dev/null     # migration 能從零套用
supabase test db </dev/null      # 全部 pgTAP 測試通過
```

App 端也要配合時（新的 RPC、欄位、錯誤碼），接著依 `flutter-dev` skill 修改 Repository 與 Model。
