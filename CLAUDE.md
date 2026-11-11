# AI 開發守則

本專案以 AI 輔助開發。每次開始工作前，先讀本檔，再讀與任務相關的 `docs/` 文件。
第一次接手本專案時，先讀 `docs/00-handoff.md`（決策原因、開發者背景、目前進度）。

## 規格優先

- `docs/` 是唯一依據。規則與文件不一致時，**停下來詢問**，不要自行決定
- 需要改變規則：先修改文件（獨立 commit），再修改程式
- 任務清單在 `docs/10-dev-tasks.md`，一次只做一個任務；完成後把該任務改為 `[x]`
- 遇到 `docs/11-open-questions.md` 中的項目，狀態為「定案」的依決定實作；「待決」的先停下來詢問使用者

## Git 規則（必須遵守）

- **每一個小變更就是一個 commit**。一個 commit 只做一件事，例如：一個 migration、一個 RPC 函式、一組測試、一個畫面、一個 bug 修正
- 不要把不相關的修改混在同一個 commit
- Commit message 使用 Conventional Commits，描述用英文：
  - `feat(booking): add create_booking rpc`
  - `test(slots): add cutoff edge cases`
  - `fix(app): handle SLOT_UNAVAILABLE on confirm screen`
  - `docs: ...`、`chore: ...`、`refactor: ...`、`ci: ...`
  - scope：`db`、`rpc`、`cron`、`push`、`app`、`booking`、`slots`、`chat`、`calendar`、`web`、`auth`
- commit 前要確認：測試通過、`flutter analyze` 無錯誤
- 不要 commit 任何密鑰（`.env`、`google-services.json`、`GoogleService-Info.plist`、service account）
- 未經使用者同意，不要 `push --force`、不要改寫已推送的歷史

## 資料庫（/supabase）

- **只新增 migration，不修改已套用的 migration 檔**。要修正就寫一個新的 migration
- 檔名：`supabase migration new <snake_case_name>`
- 每張新表都要 `enable row level security`，並同時加上 policy
- 有商業規則的寫入只能經由 RPC（見 `docs/02-architecture.md §2`）
- RPC：`security definer` + `set search_path = public`，開頭檢查 `auth.uid()`
- 錯誤用 `docs/06-backend-functions.md §1` 的錯誤碼，不要自創
- 時間一律 `timestamptz`；「日期」以店家時區計算
- 區間一律左閉右開 `[start, end)`
- **RPC 與 RLS 一定要有 pgTAP 測試**（`supabase/tests/`），執行 `supabase test db`
- 時段與預約邏輯：`docs/05-slot-algorithm.md §3` 的每個案例都要有對應的測試，測試名稱標上案例編號（例如 `B3`）
- 測試中的「現在時間」要可以注入：內部函式接受 `p_now timestamptz default now()` 參數

## Flutter（/app）

- 結構：feature-first，`features/<name>/{data,domain,presentation}`
- 狀態管理：Riverpod（用 `riverpod_annotation` 產生 provider）
- Model：`freezed` + `json_serializable`
- 路由：go_router，路由路徑以 `docs/09-screens.md` 為準
- 所有 Supabase 呼叫都放在 repository，畫面不要直接呼叫 Supabase
- 介面文字一律繁體中文（zh-TW），集中管理，不要散落在 widget 中
- 時間顯示一律轉成店家時區，格式 `M/d（E）HH:mm`
- 推播只是提示，進入畫面時一律重新查詢資料
- 業務邏輯（範例文字計算、行事曆同步）要有單元測試

## 安全

- App 端只用 anon key；service role key 只能出現在 Edge Function 的 secrets
- 新增查詢時，想一下：「另一個使用者能不能透過這個讀到不該看的資料？」

## 不確定時

- 規格沒寫清楚、或兩份文件互相矛盾 → 停下來列出選項，詢問使用者
- 需要新增套件 → 說明原因後再加入
- 需要修改資料表結構 → 先更新 `docs/03-database.md`
