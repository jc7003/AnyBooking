# 02 系統架構

## 0. 網域

- 正式網域：`anybooking.page`（Cloudflare Registrar，DNS 也由 Cloudflare 管理）
- `.page` 由 Google 管理並強制 HTTPS，Cloudflare 自動提供憑證
- 客服信箱：`support@anybooking.page`（Cloudflare Email Routing 轉寄）

## 1. 架構圖

```
┌─────────────── Flutter App（iOS / Android）───────────────┐
│  supabase_flutter                 firebase_messaging（只收推播）│
└──────┬──────────────────────────────────────▲────────────┘
       │ 讀寫資料 / RPC / Realtime 訂閱          │ 推播
┌──────▼──────────────── Supabase ─────────────┼────────────┐
│  Auth            Email / Google / Apple        │            │
│  PostgreSQL      資料表 + RLS                   │            │
│  ├ RPC 函式      所有有商業規則的寫入            │            │
│  ├ Trigger       狀態變化 → notifications、系統訊息          │
│  └ pg_cron       逾時失效、標記完成、提醒                    │
│  Realtime        對話訊息、預約列表、通知                    │
│  Storage         店家照片、大頭貼                            │
│  Edge Functions  send-push ─────────────────────► FCM ┘      │
└────────────────────────────────────────────────────────────┘

┌────────────── 靜態網站（Cloudflare Pages）──────────────┐
│  https://anybooking.page
│  /privacy  /terms                                          │
│  /.well-known/apple-app-site-association                   │
│  /.well-known/assetlinks.json                              │
│  /s/<share_code>   店家分享頁                              │
└────────────────────────────────────────────────────────────┘
```

## 2. 分工原則

| 類型 | 做法 | 例子 |
|---|---|---|
| 單純讀取 | App 直接查詢資料表，靠 RLS 限制範圍 | 店家資料、服務列表、我的預約 |
| 無規則的自有資料寫入 | App 直接寫入資料表，靠 RLS 限制 | 修改個人資料、服務項目、營業時間、設定 |
| **有商業規則的寫入** | **只能透過 RPC 函式**，資料表本身禁止 App 直接寫入 | 建立／確認／取消預約、請假 |
| 呼叫外部服務 | Edge Function | 發送 FCM 推播 |
| 定時工作 | pg_cron | 逾時失效、標記完成、提醒 |

**鐵則**：`bookings`、`time_off`、`messages`（系統訊息）、`notifications` 這幾張表，App **不能直接 INSERT / UPDATE / DELETE**，一律經由 RPC 或 trigger 寫入。

## 3. 通知流程

```
RPC 改變預約狀態
  └→ 寫入 booking_events（事件紀錄）
       └→ trigger：寫入 notifications（給對方）+ messages（系統訊息）
            └→ Database Webhook（INSERT on notifications）
                 └→ Edge Function `send-push`
                      └→ 查 devices 取得 FCM token → FCM HTTP v1 API
                           └→ token 失效（UNREGISTERED）→ 刪除該 token
```

### 3.1 Realtime（畫面即時更新）

| 表 | 訂閱條件 | 使用的畫面 |
|---|---|---|
| `bookings` | 客人：`customer_id = 自己`；店家：`shop_id = 自己的店` | C07、C08、M02、M03、M04 |
| `messages`、`conversations` | 見 [08 §1](08-chat-and-time-off.md) | S05、S06 |
| `notifications` | `user_id = 自己`（[07](07-notifications-calendar.md)） | S04、鈴鐺未讀徽章（C01、M02） |

- 表要加入 publication `supabase_realtime`（migration）。Realtime 會套用 RLS，使用者只會收到自己讀得到的資料列
- 收到事件**只當作提示**：畫面一律重新查詢，不直接使用事件內容（與推播相同）

## 4. Repo 結構

```
/app                         Flutter
  lib/
    main_dev.dart / main_prod.dart
    app/                     router、theme、DI
    core/                    supabase client、錯誤處理、時間工具、共用元件
    features/
      auth/  shop/  booking/  slots/  settings/
      chat/  notifications/  calendar_sync/  profile/
        data/                Repository（唯一呼叫 Supabase 的地方）、DTO
        domain/              Model（freezed）
        ui/<畫面>/            <畫面>_view.dart、<畫面>_view_model.dart、該畫面專用 widget
  test/
```

### 4.1 App 架構：MVVM

採用 Flutter 官方架構指南的 MVVM，ViewModel 以 Riverpod 的 `Notifier`／`AsyncNotifier`（`@riverpod` 產生）實作。

```
View ──呼叫方法──▶ ViewModel ──▶ Repository ──▶ Supabase
  ▲                    │
  └──── 狀態（state）──┘  狀態改變時 View 自動重繪
```

| 層 | 負責 | 不可以 |
|---|---|---|
| View（`*_view.dart`） | 顯示 ViewModel 的狀態、把使用者操作轉成 ViewModel 的方法呼叫、導航 | 包含商業邏輯、直接呼叫 Repository 或 Supabase |
| ViewModel（`*_view_model.dart`） | 畫面狀態（含載入中／錯誤）、處理使用者操作、組合多個 Repository 的資料 | 引用 `BuildContext` 或 widget、直接呼叫 Supabase |
| Repository（`data/`） | 存取 Supabase、DTO 與 Model 轉換、錯誤碼轉成 App 的例外 | 持有畫面狀態 |
| Model（`domain/`） | 不可變的資料結構（freezed） | 依賴 Flutter 或 Supabase |

- 一個畫面一組 View + ViewModel；跨畫面共用的狀態（例如登入者）放在 Repository 對應的 provider
- ViewModel 要有單元測試，以假的 Repository（override provider）測試

```
/supabase
  config.toml
  migrations/                依時間排序的 SQL（只新增，不修改已套用的檔案）
  functions/send-push/       Edge Function（TypeScript）
  seed.sql                   本機開發用的假資料
  tests/                     pgTAP 測試
/web                         靜態網站
/docs                        規格文件
```

## 5. Flutter 套件

| 用途 | 套件 |
|---|---|
| 後端 | `supabase_flutter` |
| 狀態管理 | `flutter_riverpod`、`riverpod_annotation` |
| 路由 / deep link | `go_router` |
| Model | `freezed`、`json_serializable` |
| 推播 | `firebase_core`、`firebase_messaging`、`flutter_local_notifications` |
| 行事曆寫入 | `device_calendar_plus`（靜默寫入，需權限；[11 Q14](11-open-questions.md)） |
| 月曆 UI | `table_calendar` |
| 時間 / 時區 | `intl`、`timezone` |
| 本機儲存 | `shared_preferences`（行事曆同步對照表、使用者偏好） |
| Apple 登入 | `sign_in_with_apple` |
| Google 登入 | `google_sign_in` |
| QR Code | `qr_flutter` |
| 系統分享選單 | `share_plus`（M11 分享連結與圖片） |
| 儲存圖片到相簿 | `gal`（M11 儲存 QR Code） |
| 開啟地圖導航、撥號 | `url_launcher` |
| 當機回報、事件分析 | `firebase_crashlytics`、`firebase_analytics`（§9） |

> 套件版本與 API 以 pub.dev 最新文件為準，加入前先確認仍有維護。

## 6. 環境

| 環境 | Supabase 專案 | Firebase 專案 | App 進入點 |
|---|---|---|---|
| local | Supabase CLI（Docker） | `anybooking`（dev App） | `main_dev.dart` |
| dev | `anybooking-dev`（Mumbai，ap-south-1） | `anybooking`（dev App） | `main_dev.dart` |
| prod | `anybooking-prod`（Tokyo，先用免費方案，M9 前升級 Pro） | `anybooking`（prod App） | `main_prod.dart` |

- Supabase 區域：dev 建立時誤選 Mumbai，專案建立後不能改區域；dev 只供開發，維持不動。prod 建立時選 **Northeast Asia (Tokyo)**，離台灣較近
- Supabase 方案：
  - 8.7、8.8 期間 prod 用免費方案（免費方案最多 2 個專案：dev + prod）
  - M9 試營運前把 prod 升級為 Pro（約 US$25／月；以官方價格為準）。原因：免費專案一週沒有使用會被暫停，期間 App、推播、排程都停；免費方案沒有每日備份。升級是在原專案切換，網址、資料、App 都不用改
  - 計費以組織為單位：prod 放在另一個組織升級 Pro，dev 留在原本的免費組織，避免 dev 也開始計費
- Firebase 只有一個專案 `anybooking`，裡面依 flavor 註冊不同 App（dev 的 package name 加 `.dev`），Firebase 專案 ID `anybooking-eee7b`。Android 設定檔 `google-services.json` 放在 `app/android/app/src/<flavor>/`（不進版控）

- Supabase URL / publishable key（新版 Supabase 對 anon key 的名稱）以 `--dart-define-from-file=env/<檔名>.json` 傳入，env 檔不進版控，提供 `env/example.json`
  - `env/local.json`：本機 Supabase（Android 模擬器用 `http://10.0.2.2:54321`）
  - `env/dev.json`：雲端 `anybooking-dev`
  - `env/prod.json`：雲端 `anybooking-prod`
- iOS / Android 以 flavor 區分 bundle id：`com.jc7003.anybooking.dev`、`com.jc7003.anybooking`
- Android 簽章（upload key）：debug 與 release build 都用同一把 upload key 簽章，Google 登入只需登記一組 SHA-1：
  - keystore 放在 `app/android/keystore.jks`，**不進版控**，並另外備份；遺失就無法用同一把 key 更新 App
  - 簽章資訊（含密碼）寫在 `app/android/key.properties`（`storeFile`、`storePassword`、`keyAlias`、`keyPassword`），**進版控**（repo 為 private；沒有 keystore 檔，密碼單獨無法簽章）。`storeFile` 相對於 `app/android/`
  - 找不到 keystore 檔時 debug／release 都退回 Android 預設的 debug 簽章，方便沒有 keystore 的環境建置（此時 Google 登入會失敗）

### 6.1 Google 登入設定

- App 以 `google_sign_in` 取得 Google ID token，再呼叫 Supabase `signInWithIdToken`（不經瀏覽器）
- env 檔的 `GOOGLE_WEB_CLIENT_ID`（Web 用戶端 ID，可公開）；未設定時登入頁不顯示 Google 按鈕
- Google Cloud（Firebase 專案 `anybooking-eee7b` 同一個 GCP 專案）需建立：
  - OAuth 用戶端「網頁應用程式」→ 其 ID 填入 env 與 Supabase
  - OAuth 用戶端「Android」：每個 package name（`com.jc7003.anybooking.dev`／`com.jc7003.anybooking`）各一個，填 upload key 的 SHA-1（上架後再為 Google Play 應用程式簽署金鑰各加一個）
- Supabase Dashboard → Authentication → Sign In / Providers → Google：啟用，Client IDs 填 Web 用戶端 ID（多個以逗號分隔），Client Secret 填 Web 用戶端密鑰
- Apple 登入：延後到申請 Apple Developer 之後

### 6.2 Auth 寄信（自訂 SMTP）

- 驗證信等 Auth 郵件經由 **Resend** 的 SMTP 寄出（Supabase 內建寄信服務只供開發用，有數量限制且常被歸為垃圾郵件）
- 寄件者：`AnyBooking <noreply@anybooking.page>`；Resend 網域 `anybooking.page`，區域 Tokyo
- DNS（Cloudflare，DNS only）：CNAME `send`、CNAME `rsend`、TXT `resend._domainkey`（DKIM），由 Resend 自動設定；TXT `_dmarc` = `v=DMARC1; p=none;`（手動新增，只觀察不擋信）
- Supabase Dashboard → Authentication → Emails → SMTP：Host `smtp.resend.com`、Port `465`、Username `resend`、Password = Resend API key（Sending access、限定 `anybooking.page`；每個環境各建一把，`supabase-dev`／`supabase-prod`）
- 本機（Supabase CLI）不經 SMTP，信件在本機郵件測試伺服器（config.toml `[local_smtp]`，`http://127.0.0.1:54324`）查看

## 7. 部署

| 項目 | 指令 / 方式 |
|---|---|
| 資料庫 | `supabase db push --linked` |
| Edge Function | `supabase functions deploy send-push` |
| Edge Function 密鑰 | `supabase secrets set FCM_SERVICE_ACCOUNT=... PUSH_WEBHOOK_SECRET=...`（本機放 `supabase/functions/.env`，範本 `.env.example`） |
| 推播 trigger 設定 | 每個環境在 SQL Editor 執行一次 `vault.create_secret`：`send_push_url`、`send_push_secret`（[06 §10](06-backend-functions.md)）；本機由 `seed.sql` 設定 |
| 網站 | push 到 `master` 時由 Cloudflare Pages 自動部署到正式網站；push 到 `main` 只產生預覽網址（§10） |
| App | 先 TestFlight / Google Play 封閉測試，之後再正式上架 |

之後可以加 GitHub Actions：PR 時跑 `flutter analyze`、`flutter test`、`supabase test db`。

## 8. 安全

- App 只持有 anon key；service role key 只放在 Edge Function secrets
- RPC 函式使用 `security definer`，函式內一律以 `auth.uid()` 驗證身分，並設定 `set search_path = public`
- 每張表都必須啟用 RLS，沒有 policy 就等於全部拒絕
- RLS 必須有 pgTAP 測試，例如「客人 A 不能讀取客人 B 的預約」

## 9. 當機回報與事件分析

- **Crashlytics**：記錄未處理的錯誤（`FlutterError.onError`、`PlatformDispatcher.onError`，視為當機），以及 Repository 轉成 `AppErrorCode.unknown` 的錯誤（非當機，方便找出沒預料到的後端錯誤）
- **Analytics**：只記錄下列事件，不記錄畫面瀏覽，參數不含任何個人資料或 ID

  | 事件 | 時機 | 參數 |
  |---|---|---|
  | `sign_up` | Email 驗證碼驗證成功 | `method`: `email` |
  | `login` | 登入成功 | `method`: `email`／`google` |
  | `booking_created` | 客人送出預約成功 | — |
  | `booking_confirmed` | 店家確認預約 | — |
  | `booking_cancelled` | 客人或店家取消預約 | `by`: `customer`／`merchant` |
  | `shop_published` | 店家公開店家頁（建立流程或店家資料頁） | — |
  | `account_deleted` | 刪除帳號成功 | — |

- **使用者識別**：登入後以 Supabase 使用者 UUID 設定 Crashlytics 的 user identifier 與 Analytics 的 user ID，登出時清除；不送 Email、名稱、電話
- **收集時機**：所有 build（debug、profile、release）都收集，依 flavor 送到 Firebase 專案 `anybooking-eee7b` 裡不同的 App，資料不會混在一起：dev（`com.jc7003.anybooking.dev`）→ App「anybooking.dev」；prod（`com.jc7003.anybooking`）→ App「anybooking」。分流由 `google-services.json` 依 package name 自動決定。debug build 的錯誤同時照常印在主控台
- 程式集中在 `core/telemetry/`（介面 + Firebase 實作），ViewModel 透過 provider 呼叫，測試用假的實作；Firebase 初始化失敗時一律不做事，不影響 App
- **測試當機**：非 prod 環境在 S07 最下方顯示「傳送測試當機」，點擊後 App 關閉，重新開啟時上傳，到 Firebase Console → Crashlytics（App 選 anybooking.dev）確認
- iOS 的 dSYM 上傳設定延後到申請 Apple Developer 之後
- 上架前：隱私權政策（8.1）與 Google Play「資料安全性」表單（8.8）要聲明收集「當機紀錄、診斷資料、App 互動」，用途為分析與除錯，不與第三方分享、不用於廣告

## 10. 網站（/web）

- 純 HTML／CSS，不使用框架、沒有建置步驟；共用樣式 `web/assets/site.css`，配色與 App 主色（`#2F6F73`）一致
- 不載入外部字型、分析或追蹤程式（網站本身不收集個人資料）；8.2 的店家分享頁才加入少量 JavaScript 查詢 Supabase（[09 §4.1](09-screens.md)）
- Supabase 連線設定放在 `web/assets/config.js`（URL 與 publishable key；這把 key 本來就公開在前端，權限由 RLS 控制）。目前指向 dev，**8.7 建立 prod 後改成 prod**
- 網址結構：每頁一個資料夾（`web/privacy/index.html` → `/privacy`），`web/404.html` 為找不到頁面
- `web/_headers`：安全性 header（`X-Content-Type-Options`、`Referrer-Policy`、禁止被嵌入 iframe）
- 部署：Cloudflare Pages 連結 GitHub repo（Git integration）
  - Production branch **`master`**、Root directory `web`、Build command 留空、Build output directory `/`
  - push 到 `main` 只產生預覽網址 `https://main.anybooking.pages.dev`，可以先確認再上線
  - Build watch paths 只包含 `web/*`，只改 App 時不會重新部署
  - 自訂網域 `anybooking.page`；`www.anybooking.page` 轉址到 `anybooking.page`
- 隱私權政策與服務條款的內容以網站上的頁面為準，修改時更新頁面上的「最後更新日期」

## 11. Branch

- `main`：開發用，所有 commit 都先進 `main`
- `master`：線上環境，Cloudflare Pages 的正式網站只從這裡部署
- 上線：在 `main` 確認後執行 `git push origin main:master`，讓 `master` 快轉到 `main`；只在使用者要求上線時執行，不 force push
- `master` 不直接 commit；萬一需要緊急修正，也先 commit 到 `main` 再推到 `master`

## 12. App 圖示、啟動畫面與商店素材

- 設計與網站圖示（`web/assets/icon.svg`）相同：月曆加打勾，白色圖形、主色底（顏色見下方）
- 所有圖片由 `tool/brand/generate.py`（Python + Pillow）產生，改設計只要改腳本重跑；不使用額外的 Flutter 套件
- Android 圖示
  - 自適應圖示（Android 8+）：`mipmap-anydpi-v26/ic_launcher.xml`，前景白色圖形（在 108dp 中的 66dp 安全範圍內）、背景色 `@color/ic_launcher_background`，含單色圖示（Android 13 主題圖示）
  - Android 7 以下使用 `mipmap-*/ic_launcher.png`
  - **dev flavor 背景改為橘色 `#C2671F`**（`src/dev/res` 覆蓋背景色與舊版圖示），同一支手機裝兩個版本時容易分辨
- **Android 用 Flutter 實際產生的配色**：App 主題是 `ColorScheme.fromSeed(#2F6F73)`，算出的主色是 `#00696E`、背景色淺色 `#F4FAFA`／深色 `#0E1415`，與種子色不同
  - 啟動畫面與自適應圖示背景、Android 7 以下的舊版圖示：`#00696E`
  - 視窗底色（`NormalTheme` 的 `windowBackground`）與底部導覽列：背景色（`values/colors.xml`、`values-night/colors.xml` 的 `app_surface`），避免啟動或轉場時閃白或閃黑
  - 網站、商店圖示（`store/google-play/`）維持 `#2F6F73`
  - 改了 `theme.dart` 的 `_seedColor` 時，要重新計算並更新 Android 的 `colors.xml`
- 啟動畫面：主色底、中間白色圖形，淺色與深色模式相同
  - Android 12+：系統啟動畫面（`values-v31`、`values-night-v31` 的 `windowSplashScreenBackground`、`windowSplashScreenAnimatedIcon`）
  - Android 11 以下：`launch_background.xml`（底色 + 置中圖形）
- iOS：先更新 `AppIcon`（不含透明度）；啟動畫面延後到申請 Apple Developer 之後
- Google Play 素材放在 `store/google-play/`：512×512 圖示、1024×500 主題圖片、商店說明（`listing.md`）、手機截圖（`screenshots/`）

