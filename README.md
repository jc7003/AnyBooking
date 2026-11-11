# AnyBooking

理髮師／店家與客人之間的線上預約 App。客人查看店家可預約的時段並送出預約，店家確認後雙方收到通知，預約可自動加入手機行事曆。

## 核心功能

- 店家自訂服務項目（以 30 分鐘為單位）、營業時間、請假、預約規則
- 客人查看可預約時段、送出預約、等待店家確認
- 推播通知（FCM）與 App 內通知中心
- 預約成功自動同步至手機行事曆（使用者首次選擇是否啟用）
- 客人與店家之間的對話功能
- 雙方各自的預約列表

## 技術架構

| 層 | 技術 |
|---|---|
| App | Flutter（iOS / Android） |
| 後端 | Supabase（Auth、PostgreSQL、RPC、Realtime、Storage、Edge Functions、pg_cron） |
| 推播 | Firebase Cloud Messaging |
| 網站 | 靜態網站（Vercel 或 Cloudflare Pages） |

## Repo 結構

```
/app        Flutter App
/supabase   資料庫 migration、RPC 函式、Edge Functions、測試
/web        靜態網站（隱私權政策、deep link 驗證檔、店家分享頁）
/docs       規格文件
CLAUDE.md   AI 開發守則（AI 每次開發前必讀）
```

## 規格文件

| 文件 | 內容 |
|---|---|
| [00 交接紀錄](docs/00-handoff.md) | 決策原因、目前進度（新接手者先讀） |
| [01 功能需求與商業規則](docs/01-requirements.md) | 所有功能與規則的唯一依據 |
| [02 系統架構](docs/02-architecture.md) | 各元件分工、環境、部署 |
| [03 資料庫結構](docs/03-database.md) | 資料表、約束、索引、RLS |
| [04 預約狀態機](docs/04-booking-state-machine.md) | 狀態、轉換、副作用 |
| [05 時段計算](docs/05-slot-algorithm.md) | 演算法與邊界測試案例 |
| [06 後端函式規格](docs/06-backend-functions.md) | RPC、Edge Functions、排程 |
| [07 通知與行事曆](docs/07-notifications-calendar.md) | 推播、通知中心、行事曆同步 |
| [08 對話與請假](docs/08-chat-and-time-off.md) | 對話系統、請假流程 |
| [09 畫面清單](docs/09-screens.md) | 客人端、店家端所有畫面 |
| [10 開發任務](docs/10-dev-tasks.md) | 拆分好的開發任務與順序 |
| [11 待決事項](docs/11-open-questions.md) | 尚未定案、採用暫定預設的項目 |
