# 00 交接紀錄（2026-11-11）

> **專案狀態（2026-12-08）**：已停止上架與銷售，轉為個人作品集。M1～M8.5 已完成；M8 剩下的 8.6～8.8 與 M9 試營運不再進行（見 `docs/10`）。作品集說明見根目錄的 `README.md`／`README.zh-TW.md`。

> 本專案的規劃是在 claude.ai 的一段對話中完成的。這份文件整理該對話的結論、重要取捨與目前進度，讓之後在 Claude Code CLI 的開發可以直接接手。
> 規則的細節以 `docs/01`～`docs/11` 為準；本文件只說明「為什麼這樣決定」與「現在做到哪」。

## 1. 專案一句話

AnyBooking：讓客人向店家（初期以理髮師為主）預約時段的 Flutter App。店家自訂服務、營業時間、請假與預約規則；客人預約後由店家確認；雙方都會收到推播，預約可自動同步到手機行事曆，並有對話功能。

## 2. 開發者背景與開發方式

- 開發者會寫程式，看得懂 Flutter／Dart 語法，但不精通
- 採用 **AI 主導開發**（Claude Code CLI），開發者負責審查、真機測試與決策
- 因此：
  - 每個任務要小，並說明做了什麼、為什麼這樣做
  - 涉及 Riverpod 資料流、SQL／RLS、iOS 原生設定時，**多解釋一點**，讓開發者看得懂、審得了
  - 每個小變更就是一個 commit（見 `CLAUDE.md`）

## 3. 重要決策與原因

| 決策 | 原因 |
|---|---|
| 後端用 **Supabase**，不用 Firebase | 預約是關聯式資料，需要大量「時段重疊」「次數統計」查詢；PostgreSQL 的 exclusion constraint 可以從資料庫層防止重複預約 |
| 推播用 **FCM**，透過 Supabase Edge Function 發送 | FCM 是 iOS／Android 推播的標準做法；Firebase 只用來推播 |
| 有商業規則的寫入**只能透過 RPC**（PostgreSQL 函式） | 檢查與寫入在同一個交易中完成，不會有併發問題；App 端無法繞過規則 |
| 時段**對齊半小時格線**（選項 B），不採連續排列 | 客人看到的時間都是整點或半點，比較直覺；緩衝時間被吸收進格線 |
| 緩衝時間、最晚下單、確認期限、每日上限、可預約範圍**全部由店家設定** | 使用者要求；每項都有預設值，店家不設定也能直接使用 |
| 「待確認」**就佔用時段**，搭配店家設定的確認期限 | 使用者要求；沒有期限的話，店家不回應時段會一直被卡住 |
| 建立預約時把規則**存成快照** | 店家之後修改設定，不影響已成立的預約 |
| 請假時**一次取消全部受影響的預約**並通知客人；「提議改期」放到 v1.1 | 保證客人一定會收到通知；先保留預約等客人回覆，會讓請假卡在中間狀態，流程複雜很多 |
| 行事曆用 `device_calendar_plus` 靜默寫入，並在**App 開啟或回到前景時同步** | `add_2_calendar` 會跳出系統畫面，無法自動；iOS 背景執行限制多，不能依賴收到推播時寫入 |
| 行事曆偏好存在**手機本地** | 行事曆屬於這支手機，不是帳號 |
| 對話：**一位客人 ↔ 一家店一個對話串**，預約狀態變化以系統訊息插入 | 歷史集中；只有預約過的客人能發起對話，避免騷擾 |
| Supabase 區域選 **Tokyo** | 離台灣最近 |
| Firebase 只建**一個專案** `anybooking`，dev／prod 以不同 App（package name）區分 | Firebase 只用來推播，分兩個專案的好處不大；代價是 dev／prod 共用同一個 FCM 服務帳號 |
| **先做 Android**，Apple Developer 延後申請（2026-11-11） | 目前手邊沒有 iPhone；Apple 登入、iOS 推播、TestFlight 等需要付費帳號的任務延後，約在 M5 前 1～2 週再申請 |
| 網站放 **Cloudflare Pages** | 網域在 Cloudflare 購買，DNS、SSL、網站在同一個地方，免費版就夠用 |

## 4. 已確定的名稱與帳號

| 項目 | 值 |
|---|---|
| App 名稱 | AnyBooking |
| GitHub repo | `jc7003/AnyBooking`（私人） |
| 網域 | `anybooking.page`（Cloudflare Registrar，自動續約，2026-11-11 購買） |
| 客服信箱（規劃） | `support@anybooking.page`（Cloudflare Email Routing 轉寄） |
| Supabase 專案 | `anybooking-dev`（已建立，Mumbai ap-south-1，Project ID `xvjorlbgdhtwujfaaqka`）；`anybooking-prod` 在 M8.7 建立 |
| Firebase 專案 | 名稱 `anybooking`，專案 ID `anybooking-eee7b`（Spark 方案；dev／prod 為同專案內不同 App） |
| Bundle ID／Package name | `com.jc7003.anybooking`，dev 為 `com.jc7003.anybooking.dev`（已在 Firebase 註冊） |
| 本機專案路徑 | `~/Documents/claude_projects/AnyBookingPage` |

## 5. 目前進度

- [x] 需求討論與規格文件（`docs/01`～`docs/11`、`CLAUDE.md`）
- [x] 所有待決事項已定案（`docs/11`）
- [x] 購買網域 `anybooking.page`
- [x] 推送到 GitHub
- [x] Google Play Console 開發者帳號
- [x] Firebase 專案 `anybooking`
- [x] Supabase 專案 `anybooking-dev`、Bundle ID
- [x] Apple Developer Program（2026-12-04 開通；iOS 只完成 Universal Links，其餘 iOS 項目隨專案轉為作品集不再進行）
- [x] M1～M8.5 開發（照 `docs/10-dev-tasks.md`）
- 2026-12-08 停止上架，轉為作品集：8.6～8.8、M9 不做

## 6. 時程預估

以開發者目前的程度、AI 主導開發、全職投入估計：**約 2～3 個月上架**。

| 週 | 內容 |
|---|---|
| 1～2 | 帳號申請、專案骨架、登入 |
| 3～6 | 預約核心（最花時間）、推播、行事曆 |
| 7～8 | 對話、請假流程、上架準備 |
| 9～12 | 封閉測試、試營運、修正 |

## 7. AI 開發時要特別小心的地方

1. **RLS 權限**：AI 容易寫得太寬鬆，每張表都要有「看不到別人資料」的測試
2. **時段與預約的邊界情況**：`docs/05` §3 的所有案例都要寫成 pgTAP 測試
3. **iOS 推播與背景行為**：APNs 設定、背景收推播、行事曆權限，只能在真機上驗證
4. **Deep link 驗證檔**：`anybooking.page/.well-known/` 底下的檔案與 App 設定要一致

## 8. 下一步建議

1. 完成 M0 準備工作
2. 從 `docs/10-dev-tasks.md` 的 M1.1 開始
