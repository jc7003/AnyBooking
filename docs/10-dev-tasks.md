# 10 開發任務

> 每個任務的大小，都是「一次交給 AI、一個 PR 或一組 commit 可以完成」。依序進行，前一個里程碑完成前不要開始下一個。
> 任務完成後，在此文件把 `[ ]` 改成 `[x]`，並一起 commit。
>
> **2026-12-08**：專案停止上架，轉為作品集。標示「不做（轉為作品集）」的項目不再進行。
> M2 的每張表在建立的 migration 中就開啟 RLS 並加上「只涉及該表」的 policy 與測試；需要跨表判斷的 policy 在 2.8 補上。

## M0 準備（你自己做，不寫程式）

- [ ] 申請 Apple Developer Program（延後：目前沒有 iPhone，先做 Android；約在 M5 前 1～2 週申請）
- [x] 申請 Google Play Console 開發者帳號
- [x] 建立 Firebase 專案 `anybooking`（單一專案，dev／prod 以不同 App 區分；只用 Cloud Messaging）
- [x] 建立 Supabase 專案 `anybooking-dev`（區域 Mumbai ap-south-1，prod 改選 Tokyo，Project ID `xvjorlbgdhtwujfaaqka`）
- [x] 購買網域：anybooking.page（Cloudflare）
- [x] 決定 Bundle ID：`com.jc7003.anybooking`（dev：`com.jc7003.anybooking.dev`）
- [ ] 安裝：Flutter SDK、Xcode、Android Studio、Docker、Supabase CLI

## M1 專案骨架

| # | 任務 | 完成條件 |
|---|---|---|
| [x] 1.1 | `supabase init`，設定 `config.toml`（Auth providers、時區） | `supabase start` 可以在本機啟動 |
| [x] 1.2 | `flutter create app`，加入套件、資料夾結構（見 [02 §4](02-architecture.md)） | `flutter analyze` 無錯誤 |
| [x] 1.3 | dev / prod flavor 與 env 設定（`--dart-define-from-file`） | 兩個 flavor 都能在模擬器啟動（Android 完成；iOS flavor 延後到開始做 iOS 時） |
| [x] 1.4 | 設定 go_router、Riverpod、主題（字型、顏色）、zh-TW 語系 | 空白的底部導覽列可以切換 |
| [x] 1.5 | 錯誤處理基礎：RPC 錯誤碼 → 中文訊息的對照 | 有單元測試 |
| [x] 1.6 | GitHub Actions：analyze + test | PR 上會自動執行 |

## M2 資料庫與帳號

| # | 任務 | 完成條件 |
|---|---|---|
| [x] 2.1 | Migration：extensions、enums | `supabase db reset` 成功 |
| [x] 2.2 | Migration：profiles + auth trigger | 註冊後自動有 profile |
| [x] 2.3 | Migration：shops、shop_settings + trigger | 建立店家時自動產生設定與 share_code |
| [x] 2.4 | Migration：services、business_hours、time_off（含約束） | pgTAP：時長非 30 倍數、營業時段重疊會失敗 |
| [x] 2.5 | Migration：bookings、booking_events（含 exclusion constraint） | pgTAP：重疊的有效預約會失敗，已取消的不會 |
| [x] 2.6 | Migration：conversations、messages、shop_blocks、reports | — |
| [x] 2.7 | Migration：devices、notifications | — |
| [x] 2.8 | Migration：跨表的 RLS policy（例如有預約／對話關係才能看到對方）+ `public_profiles` view + 全部表的 RLS 總檢查 | **pgTAP：每張表至少一個「看不到別人資料」的測試** |
| [x] 2.9 | `seed.sql`：2 家店、3 位客人、服務、營業時間 | 本機重設後有資料可以測試 |
| [x] 2.10 | App：Email 登入／登出 | 真機可以登入（模擬器 + 本機資料庫已驗證；雲端 dev 已套用 migration，真機待開發者驗證） |
| [x] 2.11 | App：Google 登入、Apple 登入（Apple 延後，見 M0） | 兩種都可以在真機登入（Google：dev 環境已在 Android 真機驗證；Apple 延後） |
| [x] 2.12 | App：S03 建立個人資料、S07 設定頁骨架 | — （模擬器 + 本機資料庫已驗證：無名稱帳號登入後進 S03，儲存後進首頁） |

## M3 店家設定

| # | 任務 | 完成條件 |
|---|---|---|
| [x] 3.1 | M01 建立店家引導流程 | 完成後 `shops` 有資料（服務／營業時間／規則步驟在 3.3～3.5 嵌入） |
| [x] 3.2 | M05 店家資料編輯 + Storage 上傳照片 | 照片可以上傳與顯示（Storage 權限已以本機 API 驗證；真機待測） |
| [x] 3.3 | M06 服務項目 CRUD + 排序 | — |
| [x] 3.4 | M07 營業時間（多時段、套用到其他天） | 時段重疊時顯示錯誤 |
| [x] 3.5 | M08 預約規則 + 即時範例 | 範例文字的計算有單元測試 |
| [x] 3.6 | 客人／店家模式切換 | — |

## M4 時段與預約（核心，最重要）

| # | 任務 | 完成條件 |
|---|---|---|
| [x] 4.1 | SQL：`ceil_to_30min` 等時間工具 | pgTAP |
| [x] 4.2 | SQL：`_check_slot` + `get_available_slots` | **[05 §3](05-slot-algorithm.md) A～F 全部案例通過 pgTAP** |
| [x] 4.3 | SQL：`get_available_dates` | pgTAP |
| [x] 4.4 | SQL：`create_booking` | **G1～G10 全部通過**，包含併發測試 |
| [x] 4.5 | SQL：`confirm_booking`、`reject_booking`、`cancel_booking`、`mark_no_show` | [04 §2](04-booking-state-machine.md) 每個轉換的允許與禁止情況都有測試 |
| [x] 4.6 | App：C02 搜尋、C03 店家頁 | — |
| [x] 4.7 | App：C04 選擇時段（月曆 + 時段格 + day_status 提示） | — |
| [x] 4.8 | App：C05 確認預約、C06 已送出 | 錯誤碼都有對應提示 |
| [x] 4.9 | App：C07 我的預約、C08 預約詳情（客人） | 各狀態的操作按鈕正確 |
| [x] 4.10 | App：M02 今日、M03 預約列表、M04 預約詳情（店家） | 確認／拒絕／取消可以操作 |
| [x] 4.11 | Realtime：預約列表即時更新 | 店家確認後，客人畫面自動更新 |

## M5 排程與通知

| # | 任務 | 完成條件 |
|---|---|---|
| [x] 5.1 | SQL：`booking_events` trigger → notifications | pgTAP：每個事件產生正確的通知 |
| [x] 5.2 | SQL：cron 函式（逾時、完成、即將逾時、提醒） | pgTAP：用固定時間測試；提醒不會重複發送 |
| [x] 5.3 | 設定 pg_cron 排程 | dev 環境實際觀察到自動失效 |
| [x] 5.4 | Edge Function `send-push` + Database Webhook | 本機以 curl 觸發可以收到推播 |
| [x] 5.5 | App：FCM 設定（iOS APNs、Android）、token 註冊 | **真機**收得到推播（iOS APNs 延後到申請 Apple Developer 後） |
| [x] 5.6 | App：前景橫幅、點擊導航、冷啟動導航 | 三種情境都在真機測過 |
| [x] 5.7 | App：S04 通知中心 + 未讀徽章 | — |

## M6 行事曆同步

| # | 任務 | 完成條件 |
|---|---|---|
| [x] 6.1 | `CalendarSyncService`（[07 §3.2](07-notifications-calendar.md)） | 同步邏輯有單元測試（以假的行事曆介面測） |
| [x] 6.2 | 首次詢問、權限處理 | 拒絕權限時的提示正確 |
| [x] 6.3 | S08 行事曆設定、選擇行事曆 | — |
| [x] 6.4 | 預約詳情的手動加入 | — |
| [x] 6.5 | 真機驗證：確認 → 新增、取消 → 刪除、使用者手動刪除後不再新增 | iOS、Android 各測一次（Android 已於 2026-11-20 通過；iOS 延後到申請 Apple Developer 後） |

## M7 對話與請假

| # | 任務 | 完成條件 |
|---|---|---|
| [x] 7.1 | SQL：`send_message`、`mark_conversation_read`、`get_or_create_conversation` | pgTAP：被封鎖時無法發送 |
| [x] 7.2 | SQL：trigger 寫入系統訊息 | — |
| [x] 7.3 | App：S05 對話列表、S06 聊天室（Realtime） | 兩支手機互傳即時顯示（Android 已於 2026-11-20 通過） |
| [x] 7.4 | App：封鎖、檢舉、M12 封鎖名單 | — |
| [x] 7.5 | SQL：`preview_time_off`、`create_time_off` | pgTAP：受影響預約全部取消，客人收到通知與系統訊息 |
| [x] 7.6 | App：M09 請假列表、M10 新增請假流程 | — |

## M8 上架準備

| # | 任務 | 完成條件 |
|---|---|---|
| [x] 8.1 | `/web` 靜態網站：首頁、隱私權政策、服務條款 | 部署到 anybooking.page（2026-11-23 上線，`master` 部署） |
| [x] 8.2 | 店家分享頁 `/s/:shareCode` + deep link 驗證檔（[09 §4.1、§4.2](09-screens.md)） | 分享頁顯示店家與服務；`assetlinks.json` 通過 Google 的驗證 API（2026-12-02，dev／prod 兩個 package 皆 `linked`） |
| [x] 8.3 | App：deep link 處理（App Links intent-filter、`/s/:shareCode` → 店家頁）、M11 分享與 QR Code | 點連結可以直接開啟 App（2026-12-02 Android dev 版驗證通過；M11 待真機確認分享與儲存圖片） |
| [x] 8.4 | 刪除帳號：`_delete_account` + Edge Function `delete-account`（需 Email 驗證碼，伺服器檢查 JWT `amr`）+ S09 | 刪除後對方看到「已刪除的使用者」；沒有剛驗證過驗證碼的 session 無法刪除（Android 已於 2026-11-23 通過） |
| [x] 8.5 | Crashlytics、基本事件分析 | Android 測試當機已出現在 Firebase Crashlytics（2026-11-24） |
| 8.6 | App 圖示、啟動畫面、商店截圖與說明 | —（不做：轉為作品集） |
| 8.7 | 建立 prod 環境（Supabase 區域 Tokyo、先用免費方案；Firebase prod App），套用 migration | —（不做：轉為作品集） |
| 8.8 | TestFlight、Google Play 封閉測試 | 測試人員可以安裝（不做：轉為作品集） |

## 優化項目

**優先順序**：O1～O5 已完成。

| # | 項目 | 說明 |
|---|---|---|
| [x] O1 | 註冊改用 Email 驗證碼 | 目前雲端註冊後要點驗證信的連結（[01](01-requirements.md) §帳號）。改成寄 6 位數驗證碼，在 App 內輸入完成驗證（Supabase `verifyOTP`，Email 範本改用 `{{ .Token }}`）。需先更新 01、09（新增輸入驗證碼的畫面）再實作。**優先**：手機上點驗證連結後會導向 Site URL，網站（M8）完成前沒有可顯示的頁面，改用驗證碼就不需要連結 |
| [x] O2 | Email 欄位只能輸入 Email 格式 | 目前已設定 `TextInputType.emailAddress`，但中文輸入法仍可能輸入中文、空白。改為只允許 Email 可用的字元（英數與 `@ . _ % + -`），並關閉自動校正與建議 |
| [x] O3 | 自訂 SMTP 寄送驗證信 | Supabase 內建寄信服務只供開發用：有寄送數量限制，Hotmail／Outlook 常歸為垃圾郵件。改用自訂 SMTP（例如 Resend），寄件者 `noreply@anybooking.page`，在 Cloudflare DNS 設定 SPF／DKIM；dev、prod 都要在 Dashboard 設定。驗證信、O1 的驗證碼都經由它寄出 |
| [x] O4 | S07「個人資料」頁 | 目前 S07 的「個人資料」只顯示「即將推出」。新增個人資料頁 S10 `/settings/profile`（09 §3.11）：修改名稱（必填）、電話（選填）、大頭貼（上傳到 Storage，`avatar_path`），沿用 S03 的欄位檢查；顯示登入的 Email（不可修改）。直接更新自己的 `profiles`（RLS 已允許）。需先在 09 補上畫面規格；大頭貼的 bucket 與尺寸限制見 03 |
| [x] O5 | S07「通知」設定頁 | 目前 S07 的「通知」只顯示「即將推出」。使用者選 (a)：只顯示系統通知權限狀態＋[開啟通知]／[前往系統設定]（不需改資料庫），見 09 §3.12、07 §2.4。(b) 依類型開關（偏好存在資料庫、由 `send-push` 判斷）留待之後 |
| [x] O6 | 忘記密碼 | S02 [忘記密碼？] → S02b（09 §3.13）：寄 6 位數驗證碼，輸入驗證碼與新密碼後重設並登入；Reset Password 範本改用 `{{ .Token }}` |

## M9 試營運（不做：轉為作品集）

- [ ] 試營運前把 prod 的 Supabase 升級為 Pro（[02 §6](02-architecture.md)）
- [ ] 找 2～3 位理髮師與他們的熟客實際使用 2～4 週
- [ ] 收集問題，更新 [11 待決事項](11-open-questions.md) 與規格文件
- [ ] 修正後正式上架

## v1.1 之後

- 改期提議（[08 §3](08-chat-and-time-off.md)）
- 對話傳送圖片
- 一家店多位設計師
- 線上付訂金
- 評價
- 地圖搜尋
