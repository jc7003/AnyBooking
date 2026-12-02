---
name: git-workflow
description: AnyBooking 的 Git 規則：commit 粒度、Conventional Commits 訊息、commit 前檢查、密鑰與個人檔案、main／master 分支與上線。執行 git commit 或 git push 之前必須使用。
---

# AnyBooking Git 規則（必須遵守）

Branch 與上線的依據是 `docs/02-architecture.md §11`，密鑰的依據是 `§6`。

## 1. 一個 commit 只做一件事

- **每一個小變更就是一個 commit**，例如：一個 migration、一個 RPC 函式、一組測試、一個畫面、一個 bug 修正
- 不要把不相關的修改混在同一個 commit
- 規則改變時：**先改 docs（獨立 commit），再改程式**
- 任務完成後，在 `docs/10-dev-tasks.md` 把任務改為 `[x]`；需要時同步更新 CLAUDE.md「目前狀態」。這屬於獨立的 `docs:` commit
- 一個任務通常是一串 commit：`docs:`（規格）→ `feat(db)`／`feat(rpc)` → `test(...)` → `feat(app)` → `docs: mark … done`

## 2. Commit message

Conventional Commits，**描述用英文**、小寫開頭、祈使句、不加句點：

```
feat(booking): add create_booking rpc
test(slots): add cutoff edge cases
fix(app): handle SLOT_UNAVAILABLE on confirm screen
docs: specify app icon, launch screen and store assets
chore: add brand asset generator script
```

- type：`feat`、`fix`、`test`、`docs`、`chore`、`refactor`、`ci`
- scope：`db`、`rpc`、`cron`、`push`、`app`、`booking`、`slots`、`chat`、`calendar`、`web`、`auth`。不屬於任何一個時就省略 scope
- 需要說明「為什麼」時，空一行後寫內文
- 結尾一律加上：

```
Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
```

寫法：

```bash
git commit -qm "feat(app): add time off list screen

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

## 3. Commit 前

1. `git status --short`、`git diff`：確認要 commit 的就是這次的修改
   - **只 `git add` 這次改的檔案**（列出路徑），不用 `git add -A`、`git add .`
   - 使用者自己改的、或看不懂的修改（例如某個檔案裡多了奇怪的字）→ 不要一起 commit，先問使用者
2. 依改到的範圍跑檢查，全部通過才 commit：

| 改到 | 檢查 |
|---|---|
| `app/` | `dart run build_runner build --delete-conflicting-outputs`（改了 freezed／riverpod／json 時）、`dart format lib test`、`flutter analyze`、`flutter test` |
| `supabase/` | `supabase test db </dev/null`（`</dev/null` 避免 CLI 卡住） |
| `web/` | 用瀏覽器或 curl 看過頁面 |
| 只有文件 | 不需要 |

3. 不要用 `--no-verify` 跳過檢查；檢查失敗就修正後再 commit

## 4. 不可以 commit 的檔案

| 檔案 | 原因 |
|---|---|
| `.env`、`supabase/functions/.env`、`app/env/*.json`（`example.json` 除外） | Supabase URL／key 等設定 |
| `google-services.json`、`GoogleService-Info.plist` | Firebase 設定 |
| service account JSON | FCM 推播密鑰 |
| `*.jks`（`app/android/keystore.jks`） | 簽章 keystore；遺失就無法更新 App，另外備份 |
| `import_files/` | 開發者的個人檔案 |
| `*.g.dart`、`*.freezed.dart`、`__pycache__/` | 產生的檔案（已在 `.gitignore`） |

- **例外：`app/android/key.properties`（keystore 密碼）要進版控**，這是開發者的決定（`docs/02 §6`；repo 為 private，沒有 keystore 檔，只有密碼無法簽章）
- 不要在對話中印出密鑰的內容，也不要要求使用者把密碼或 key 貼到對話裡

## 5. Branch 與 push

- **commit 一律在 `main`**。`master` 是線上環境（Cloudflare Pages 的正式網站從這裡部署），不直接 commit
- **`git push` 只在使用者要求時執行**：`git push origin main`
- **上線**：使用者要求上線時才執行 `git push origin main:master`，讓 `master` 快轉到 `main`
  - 上線前確認 `main` 乾淨、CI 通過
  - 上線後用 curl 檢查 https://anybooking.page
  - 如果包含 migration 或 Edge Function 的變更，先列出要部署的項目，問過使用者再部署（`supabase db push --linked`、`supabase functions deploy …`）
- 萬一需要緊急修正，也是先 commit 到 `main` 再推到 `master`
- **未經使用者同意**：不要 `push --force`、不要 `reset --hard`、不要改寫已推送的歷史（`rebase`、`commit --amend` 已推送的 commit）

## 6. 完成後回報

- 列出這次的 commit（`git log --oneline origin/main..HEAD`）
- 說明是否已 push；還沒 push 就問使用者要不要 push
