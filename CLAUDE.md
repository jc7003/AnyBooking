# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

# AI 開發守則

本專案以 AI 輔助開發。每次開始工作前，先讀本檔，再讀與任務相關的 `docs/` 文件。
第一次接手本專案時，先讀 `docs/00-handoff.md`（決策原因、開發者背景、目前進度）。

開發者看得懂 Flutter／Dart 但不精通，負責審查與真機測試：涉及 Riverpod 資料流、SQL／RLS、iOS 原生設定時，要多說明做了什麼、為什麼。

## 目前狀態

M1～M4（骨架、資料庫與帳號、店家設定、時段與預約）已完成。M5（通知與排程）、M6（行事曆同步）、M7（對話與請假）已完成（Android 真機驗證通過；iOS 延後到申請 Apple Developer 後）：`/supabase` 另有通知 trigger 與 `render_notification`、系統訊息 `render_system_message`、pg_cron 排程函式、`send-push` Edge Function 與 pg_net trigger、對話 RPC（`send_message`／`mark_conversation_read`／`get_or_create_conversation`）、請假 RPC（`preview_time_off`／`create_time_off`），以及 `bookings`、`notifications`、`messages`、`conversations` 的 Realtime publication；`/app` 另有 `features/notifications`（FCM、通知中心）、`features/calendar_sync`（`device_calendar_plus`、S08）、`features/chat`（S05、S06、封鎖／檢舉、M12）、`features/time_off`（M09、M10）。`/web` 是純 HTML／CSS 靜態網站（首頁、`/privacy`、`/terms`），由 Cloudflare Pages 從 `master` 部署到 anybooking.page（`docs/02 §10`）。Email 註冊改用 6 位數驗證碼（S02a `/login/verify`），忘記密碼也用驗證碼（S02b `/login/reset-password`）；雲端 Email 範本在 `supabase/templates/`（confirmation、recovery、magic_link），需貼到 Dashboard。S07 另有 S10 個人資料（`/settings/profile`，大頭貼）、S11 通知設定（`/settings/notifications`，只顯示權限）。M8 已完成 8.4 刪除帳號：Edge Function `delete-account`（需 Email 驗證碼）呼叫 `_delete_account`，移除未來預約並關閉對話（`party_deleted_at`）；對話可移除（RPC `hide_conversation`：一般只對自己隱藏，對方已刪除帳號時永久刪除）。當機回報與事件分析在 `core/telemetry`（Crashlytics、Analytics，`docs/02 §9`）。下一個任務見 `docs/10-dev-tasks.md`：M8 上架準備（剩 8.2、8.3、8.6～8.8）。本機測試帳號見 `supabase/seed.sql`。

## 常用指令

```bash
# Supabase（本機需 Docker）
supabase start                       # 啟動本機 Supabase
supabase db reset                    # 重跑全部 migration + seed.sql
supabase migration new <name>        # 新增 migration
supabase test db                     # 跑全部 pgTAP 測試（supabase/tests/）
supabase test db supabase/tests/<file>.sql   # 只跑單一測試檔

# Flutter（在 /app 底下）
dart run build_runner build --delete-conflicting-outputs   # 產生 freezed / riverpod / json 程式碼
flutter analyze
flutter test
flutter test test/<path>_test.dart --plain-name "<test name>"   # 單一測試
flutter run --flavor dev -t lib/main_dev.dart --dart-define-from-file=env/local.json   # 連本機 Supabase；env/dev.json 連雲端 dev

# 部署
supabase db push --linked
supabase functions deploy send-push
supabase functions deploy delete-account   # 刪除帳號（需 Email 驗證碼，docs/06 §10）
```

`env/*.json`（Supabase URL / anon key）不進版控，範本為 `env/example.json`。

## 架構重點（細節見 `docs/02-architecture.md`）

- **寫入分三類**：單純讀取與自有資料寫入 → App 直接查表、靠 RLS；有商業規則的寫入 → 只能經由 RPC；外部服務 → Edge Function。`bookings`、`time_off`、`messages`（系統訊息）、`notifications` App 不可直接 INSERT/UPDATE/DELETE
- **通知管線**：RPC 改變預約狀態 → 寫 `booking_events` → trigger 寫 `notifications` + 系統訊息 → Database Webhook → Edge Function `send-push` → FCM（token 失效時刪除）
- **定時工作**（逾時失效、標記完成、提醒）由 pg_cron 呼叫 SQL 函式，函式要接受 `p_now` 以便測試
- **時段**：對齊 30 分鐘格線；「待確認」就佔用時段；建立預約時把店家規則存成快照；重複預約由 exclusion constraint 在資料庫層擋下（`docs/05`、`docs/04`）
- **行事曆**：`device_calendar_plus` 靜默寫入，在 App 開啟／回到前景時同步，偏好存在手機本地（`docs/07 §3`）
- **環境**：local（Supabase CLI）/ dev / prod，App 以 flavor 與 `main_dev.dart`、`main_prod.dart` 區分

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
- 不要 commit 任何密鑰（`.env`、`google-services.json`、`GoogleService-Info.plist`、service account、`*.jks` keystore）
  - 例外：`app/android/key.properties`（keystore 密碼）依開發者決定進版控（見 `docs/02-architecture.md §6`）
- 未經使用者同意，不要 `push --force`、不要改寫已推送的歷史
- Branch：commit 一律在 `main`；`master` 是線上環境（正式網站由它部署），只在使用者要求上線時以 `git push origin main:master` 更新（`docs/02-architecture.md §11`）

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

- 架構：**MVVM**（見 `docs/02-architecture.md §4.1`），feature-first：`features/<name>/{data,domain,ui/<畫面>}`
  - View（`*_view.dart`）只顯示狀態與轉發操作；ViewModel（`*_view_model.dart`）不碰 `BuildContext`；Supabase 只在 Repository
- 狀態管理：Riverpod；ViewModel 用 `@riverpod` 的 `Notifier`／`AsyncNotifier`
- Model：`freezed` + `json_serializable`
- 路由：go_router，路由路徑以 `docs/09-screens.md` 為準
- 所有 Supabase 呼叫都放在 repository，畫面不要直接呼叫 Supabase
- 介面文字一律繁體中文（zh-TW），集中管理，不要散落在 widget 中
- 時間顯示一律轉成店家時區，格式 `M/d（E）HH:mm`
- 推播只是提示，進入畫面時一律重新查詢資料
- 業務邏輯（範例文字計算、行事曆同步）與 ViewModel 要有單元測試（以假 Repository 測）

## 安全

- App 端只用 anon key；service role key 只能出現在 Edge Function 的 secrets
- 新增查詢時，想一下：「另一個使用者能不能透過這個讀到不該看的資料？」

## 不確定時

- 規格沒寫清楚、或兩份文件互相矛盾 → 停下來列出選項，詢問使用者
- 需要新增套件 → 說明原因後再加入
- 需要修改資料表結構 → 先更新 `docs/03-database.md`
