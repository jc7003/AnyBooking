# AnyBooking

[English](README.md) | **繁體中文**

理髮師、個人工作室與熟客之間的預約 App。客人查看店家可預約的時段並送出預約，店家確認後雙方都會收到推播，預約也可以自動寫入手機行事曆。

使用 **Flutter**（iOS／Android）與 **Supabase**（PostgreSQL、RPC、RLS、Realtime、Edge Functions、pg_cron）開發。

> **作品集專案。** 開發已完成到上架準備階段，並在 Android 真機上驗證過，但沒有正式上架。詳見[專案狀態](#專案狀態)。

---

## 目錄

1. [截圖](#截圖)
2. [重點](#重點)
3. [技術棧](#技術棧)
4. [系統架構](#系統架構)
5. [Flutter 架構](#flutter-架構)
   - [目錄結構](#51-目錄結構)
   - [MVVM 分層](#52-mvvm-分層)
   - [一次操作的資料流](#53-一次操作的資料流)
   - [App 啟動與全域元件](#54-app-啟動與全域元件)
   - [Feature 相依關係](#55-feature-相依關係)
   - [Provider 關係圖](#56-provider-關係圖)
   - [路由與導航](#57-路由與導航)
   - [橫跨全域的機制](#58-橫跨全域的機制)
6. [後端重點](#後端重點)
7. [測試](#測試)
8. [在本機執行](#在本機執行)
9. [規格文件](#規格文件)
10. [專案狀態](#專案狀態)

---

## 截圖

<!-- TODO：把截圖放到 docs/screenshots/，再替換下方的佔位文字 -->

| 客人：店家頁 | 客人：選擇時段 | 客人：我的預約 |
|:---:|:---:|:---:|
| _待補_<br>`docs/screenshots/shop-page.png` | _待補_<br>`docs/screenshots/slot-picker.png` | _待補_<br>`docs/screenshots/my-bookings.png` |
| **店家：今日** | **對話** | **店家：分享 QR Code** |
| _待補_<br>`docs/screenshots/merchant-today.png` | _待補_<br>`docs/screenshots/chat-room.png` | _待補_<br>`docs/screenshots/share-shop.png` |

## 重點

- **嚴謹的 MVVM + Riverpod 分層。** 每個畫面都是一組 View + ViewModel。只有 Repository 會呼叫 Supabase，而且每個 Repository 都是介面，測試時換成假的實作。App 共有 156 個手寫的 Dart 原始檔、46 個測試檔、21 個假 Repository／Gateway。
- **商業規則放在資料庫。** 有規則的寫入（建立、確認、取消預約、請假）一律經由 PostgreSQL 的 RPC 函式，在同一個交易中完成。Row Level Security 限制每個使用者能讀到的資料。Exclusion constraint 從資料庫層擋下重複預約。共有 30 個 migration、29 個 pgTAP 測試檔。
- **事件驅動的通知。** 狀態改變時寫入一筆 `booking_events`，trigger 再寫入 App 內通知與對話中的系統訊息，最後由 webhook 呼叫 Edge Function 發送 FCM 推播。
- **即時更新。** 預約列表、對話、通知徽章透過 Supabase Realtime 即時更新。預約會靜默寫入手機行事曆，每次 App 回到前景時重新同步。
- **Deep link。** 每家店都有分享頁 `https://anybooking.page/s/<code>`，Android App Links 與 iOS Universal Links 會直接在 App 中開啟，店家也可以把它分享成 QR Code 卡片。
- **規格優先、AI 輔助開發。** 每條規則都先寫進 `docs/` 再實作。主要由 Claude Code 依照 `CLAUDE.md` 與 `.claude/skills/` 的規則實作，開發者負責審查與真機測試。

## 技術棧

| 類別 | 技術 |
|---|---|
| App | Flutter 3.47、Dart 3.13 |
| 狀態管理／DI | `flutter_riverpod` 3 + `riverpod_generator`（以程式碼產生 provider） |
| 導航 | `go_router` 18（`StatefulShellRoute`、redirect 守門） |
| Model | `freezed` + `json_serializable`（不可變 Model、snake_case JSON） |
| 後端 | Supabase：Auth（Email 驗證碼、Google）、PostgreSQL + RLS、RPC、Realtime、Storage、Edge Functions（TypeScript）、pg_cron、pg_net |
| 推播／監控 | Firebase Cloud Messaging、Crashlytics、Analytics |
| 裝置整合 | `device_calendar_plus`、`flutter_local_notifications`、`share_plus`、`gal`、`qr_flutter`、`image_picker` |
| 網站 | Cloudflare Pages 上的靜態 HTML／CSS（店家分享頁、隱私權政策、`assetlinks.json`、`apple-app-site-association`） |
| CI | GitHub Actions：產生程式碼、檢查格式、`flutter analyze`、`flutter test` |
| 語系 | 繁體中文（zh-TW），使用 `flutter gen-l10n` |

## 系統架構

```mermaid
flowchart TB
    subgraph App["Flutter App（iOS / Android）"]
        UI["View + ViewModel"]
        Repo["Repository"]
        FCMClient["firebase_messaging"]
        Cal["手機行事曆"]
    end

    subgraph Supabase
        Auth["Auth<br/>Email 驗證碼 / Google"]
        DB[("PostgreSQL<br/>資料表 + RLS")]
        RPC["RPC 函式<br/>（所有有規則的寫入）"]
        Trg["Trigger<br/>事件 → 通知、系統訊息"]
        Cron["pg_cron<br/>逾時失效／標記完成／提醒"]
        RT["Realtime"]
        Storage["Storage<br/>店家照片、大頭貼"]
        EF["Edge Functions<br/>send-push、delete-account"]
    end

    FCM["Firebase Cloud Messaging"]

    subgraph Web["靜態網站（Cloudflare Pages）"]
        Share["/s/:shareCode<br/>店家分享頁"]
        WellKnown["/.well-known/<br/>assetlinks.json、AASA"]
    end

    UI --> Repo
    Repo -- "查表（RLS）" --> DB
    Repo -- "rpc()" --> RPC
    Repo --> Auth
    Repo --> Storage
    Repo -- "刪除帳號" --> EF
    RPC --> DB
    DB --> Trg
    Cron --> DB
    Trg -- "INSERT notifications<br/>（pg_net webhook）" --> EF
    EF --> FCM --> FCMClient
    DB -- "資料變化" --> RT -- "提示：重新查詢" --> Repo
    UI -. "靜默寫入" .-> Cal
    Share -. "App Links / Universal Links" .-> App
```

**分工原則：**

| 操作類型 | 做法 | 例子 |
|---|---|---|
| 單純讀取 | App 直接查表，由 RLS 限制範圍 | 店家資料、服務列表、我的預約 |
| 沒有規則的自有資料寫入 | App 直接寫入資料表，由 RLS 限制 | 個人資料、服務項目、營業時間 |
| **有商業規則的寫入** | **只能經由 RPC**，App 無法直接 INSERT／UPDATE／DELETE 這些資料表 | 建立／確認／取消預約、請假 |
| 外部服務 | Edge Function | FCM 推播、刪除帳號 |
| 定時工作 | pg_cron 呼叫 SQL 函式 | 待確認逾時失效、標記完成、提醒 |

## Flutter 架構

採用 [Flutter 官方架構指南](https://docs.flutter.dev/app-architecture)的 MVVM。ViewModel 是以 `@riverpod` 產生的 Riverpod `Notifier`／`AsyncNotifier`。Riverpod 同時是依賴注入（DI）容器，因此每一層在測試中都可以替換。

### 5.1 目錄結構

```
app/lib/
├── main_dev.dart / main_prod.dart   進入點，兩者都呼叫 bootstrap() 並指定預期的環境
├── app/                             App 層級的組裝
│   ├── bootstrap.dart               檢查環境設定、初始化 Supabase／Firebase、runApp(ProviderScope)
│   ├── app.dart                     MaterialApp.router、主題、語系、全域元件
│   ├── router.dart / routes.dart    GoRouter 設定、redirect 規則、路由常數
│   ├── app_shell.dart               底部導覽列（客人模式／店家模式）
│   ├── push_handler.dart            推播與連結的前景橫幅、點擊開啟
│   └── pending_route.dart           登入流程中暫存的目的地
├── core/                            與 feature 無關的共用程式
│   ├── config/                      Env（來自 --dart-define-from-file）
│   ├── error/                       AppException、AppErrorCode、錯誤訊息
│   ├── time/                        clockProvider、店家時區工具
│   ├── format/                      日期、時長文字
│   ├── supabase/                    supabaseClientProvider
│   ├── telemetry/                   以 Telemetry 介面包裝 Crashlytics + Analytics
│   ├── launch/                      外部連結、分享面板／相簿
│   └── widgets/                     讀取中、錯誤等共用元件
├── features/<name>/                 每個功能一個資料夾
│   ├── data/                        <name>_repository.dart：唯一呼叫 Supabase 的地方
│   ├── domain/                      freezed Model 與純 Dart 邏輯（不依賴 Flutter、Supabase）
│   └── ui/<畫面>/                    <畫面>_view.dart + <畫面>_view_model.dart + 畫面專用 widget
└── l10n/                            app_zh.arb（所有介面文字）
```

Feature 列表：`auth`（登入）、`profile`（個人資料）、`mode`（客人／店家模式）、`shop`（店家設定）、`explore`（首頁、搜尋、店家頁、分享連結）、`booking`（時段、預約流程、雙方的預約列表）、`calendar_sync`（行事曆同步）、`notifications`（通知）、`chat`（對話）、`time_off`（請假）、`settings`（設定）。

### 5.2 MVVM 分層

```mermaid
flowchart LR
    View["<b>View</b><br/>ConsumerWidget<br/>*_view.dart"]
    VM["<b>ViewModel</b><br/>@riverpod AsyncNotifier<br/>*_view_model.dart"]
    RepoI["<b>Repository</b><br/>abstract interface class<br/>data/*_repository.dart"]
    RepoImpl["SupabaseXRepository"]
    Fake["FakeXRepository<br/>（測試用）"]
    SB[("Supabase")]
    Model["<b>Model</b><br/>freezed，domain/"]

    View -- "呼叫方法" --> VM
    VM -- "狀態（AsyncValue）" --> View
    VM -- "ref.read(xRepositoryProvider)" --> RepoI
    RepoImpl -. "實作" .-> RepoI
    Fake -. "實作" .-> RepoI
    RepoImpl -- "查表 / rpc" --> SB
    RepoI -- "回傳" --> Model
    VM -- "持有" --> Model
```

| 層 | 負責 | 不可以 |
|---|---|---|
| **View**（`*_view.dart`） | 顯示 ViewModel 的狀態、把使用者操作轉成 ViewModel 的方法呼叫、導航、對話框 | 包含商業邏輯、呼叫 Repository 或 Supabase |
| **ViewModel**（`*_view_model.dart`） | 畫面狀態（讀取中／錯誤／資料）、處理操作、組合多個 Repository | 使用 `BuildContext` 或 widget、呼叫 Supabase、import `material.dart` |
| **Repository**（`data/`） | 查表與 RPC、JSON ↔ Model 轉換、把所有錯誤轉成 `AppException` | 持有畫面狀態 |
| **Model**（`domain/`） | 不可變資料（freezed）與純商業邏輯 | 依賴 Flutter 或 Supabase |

維持分層的規則：

- **一個畫面一組 View + ViewModel。** 跨畫面共用的狀態（登入者、目前模式）放在 Repository 旁的 provider。
- **Repository 是介面。** `abstract interface class TimeOffRepository` 在 App 中由 `SupabaseTimeOffRepository` 實作，測試中則是 `FakeTimeOffRepository`。
- **只有一種錯誤型別。** Repository 的每個方法都包在 `_guard()` 裡，把 Postgres、Auth、網路錯誤一律轉成 `AppException(AppErrorCode)`，ViewModel 只需要處理這一種。
- **操作失敗不會蓋掉畫面。** 只有 `build()` 失敗才會變成 `AsyncError`。操作（刪除、確認等）失敗時保留畫面上的資料，把錯誤放在狀態的 `AppErrorCode? error` 欄位。

### 5.3 一次操作的資料流

以店家「請假列表」刪除一筆請假為例（`features/time_off`）：

```mermaid
sequenceDiagram
    actor User as 使用者
    participant V as TimeOffListView
    participant VM as TimeOffListViewModel
    participant R as TimeOffRepository
    participant DB as Supabase（RLS）

    Note over VM: build()：fetchMyShopOrThrow → fetchUpcoming → AsyncData(state)
    User->>V: 點刪除
    V->>VM: delete(id)
    VM->>R: delete(id)
    R->>DB: DELETE time_off WHERE id = …
    alt RLS 允許（本人、尚未開始）
        DB-->>R: 成功
        R-->>VM: 完成
        VM->>VM: if (!ref.mounted) return
        VM-->>V: AsyncData(移除該筆, error: null)
    else 任何錯誤
        DB-->>R: PostgrestException／網路錯誤
        R-->>VM: throw AppException(code)
        VM-->>V: AsyncData(原本的資料, error: code)
        V->>User: 顯示 error.message(l10n)
    end
```

Repository（[`time_off_repository.dart`](app/lib/features/time_off/data/time_off_repository.dart)）：單純讀取直接查表，有規則的寫入走 RPC。

```dart
abstract interface class TimeOffRepository {
  Future<List<TimeOff>> fetchUpcoming(String shopId, {required DateTime now});
  Future<void> delete(String timeOffId);
  Future<List<AffectedBooking>> preview(DateTime start, DateTime end);
  Future<TimeOffResult> create(DateTime start, DateTime end, {String? reason, String? messageToCustomers});
}

class SupabaseTimeOffRepository implements TimeOffRepository {
  @override
  Future<List<TimeOff>> fetchUpcoming(String shopId, {required DateTime now}) =>
      _guard(() async {
        final rows = await _client
            .from('time_off')
            .select('id, starts_at, ends_at, reason') // 明列欄位
            .eq('shop_id', shopId)
            .gt('ends_at', now.toUtc().toIso8601String())
            .order('starts_at');
        return rows.map(TimeOff.fromJson).toList();
      });

  @override
  Future<List<AffectedBooking>> preview(DateTime start, DateTime end) =>
      _guard(() async {
        final rows = await _client.rpc<List<dynamic>>('preview_time_off', params: {
          'p_starts_at': start.toUtc().toIso8601String(),
          'p_ends_at': end.toUtc().toIso8601String(),
        });
        // ...
      });
}
```

ViewModel（[`time_off_list_view_model.dart`](app/lib/features/time_off/ui/list/time_off_list_view_model.dart)）：每個操作都是同樣的寫法。

```dart
@riverpod
class TimeOffListViewModel extends _$TimeOffListViewModel {
  @override
  Future<TimeOffListState> build() async {
    final shop = await fetchMyShopOrThrow(ref);
    final items = await ref
        .read(timeOffRepositoryProvider)
        .fetchUpcoming(shop.id, now: ref.read(clockProvider)()); // 可替換的時鐘
    return TimeOffListState(timezone: shop.timezone, items: items);
  }

  Future<void> delete(String timeOffId) async {
    final current = state.value;
    if (current == null) return;
    try {
      await ref.read(timeOffRepositoryProvider).delete(timeOffId);
      if (!ref.mounted) return; // await 之後一定先檢查
      state = AsyncData(current.copyWith(
        items: [for (final t in current.items) if (t.id != timeOffId) t],
        error: null,
      ));
    } on AppException catch (e) {
      if (ref.mounted) state = AsyncData(current.copyWith(error: e.code));
    }
  }
}
```

View 依 `AsyncValue` 切換顯示：

```dart
body: switch (ref.watch(timeOffListViewModelProvider)) {
  AsyncData(:final value) => /* 列表、value.error?.message(l10n) */,
  AsyncError(:final error) => LoadErrorView(error: error, onRetry: ...),
  _ => const Center(child: CircularProgressIndicator()),
},
```

### 5.4 App 啟動與全域元件

```mermaid
flowchart TB
    Main["main_dev.dart / main_prod.dart"] --> Boot["bootstrap(expectedEnv)"]
    Boot --> E["Env.ensureValid<br/>（設定要符合進入點）"]
    Boot --> S["Supabase.initialize"]
    Boot --> P["PushSetup.initialize<br/>（Firebase、FCM、本機通知）"]
    Boot --> T["TelemetrySetup.initialize<br/>（Crashlytics、Analytics）"]
    Boot --> Scope["runApp(ProviderScope)"]
    Scope --> App["AnyBookingApp"]
    App -. "watch" .-> PR["pushRegistrationProvider<br/>登入後註冊 FCM token"]
    App -. "watch" .-> TU["telemetryUserSyncProvider<br/>當機回報的使用者 ID"]
    App --> MAR["MaterialApp.router<br/>zh-TW、淺色／深色主題"]
    MAR -- "builder" --> CSH["CalendarSyncHost<br/>啟動、預約變化、<br/>回到前景時同步"]
    CSH --> PH["PushHandler<br/>前景橫幅、點擊開啟、<br/>冷啟動、分享連結"]
    PH --> Router["routerProvider（GoRouter）"]
    Router --> Entry["啟動頁／登入／建立個人資料"]
    Router --> Shell["AppShell（StatefulShellRoute）"]
    Shell --> Cust["客人分頁<br/>首頁 · 我的預約 · 對話 · 設定"]
    Shell --> Shop["店家分頁<br/>今日 · 預約 · 對話 · 設定"]
```

- `CalendarSyncHost` 與 `PushHandler` 透過 `MaterialApp.router` 的 `builder` 包住整個 Navigator，所以不管目前在哪個畫面，它們都會一直存在。
- `AppShell` 有六個分頁 branch（客人：首頁、我的預約；店家：今日、預約；共用：對話、設定），依目前模式顯示其中四個，所以切換模式時每個分頁的導航紀錄都會保留。

### 5.5 Feature 相依關係

這張圖是依各 feature 資料夾之間實際的 `import` 畫出來的，箭頭表示「import 自」。Feature 之間只會 import 對方的 `data`（provider）與 `domain`（Model）。例外是兩個共用的 UI 元件：通知鈴鐺，以及請假畫面借用的預約列表項目。

```mermaid
flowchart BT
    auth["auth<br/><i>登入、authUserProvider</i>"]
    shop["shop<br/><i>店家設定、myShop</i>"]
    mode["mode<br/><i>客人／店家模式</i>"]
    profile["profile"]
    notifications["notifications<br/><i>FCM、通知中心</i>"]
    booking["booking<br/><i>時段、預約流程、列表</i>"]
    calendar["calendar_sync"]
    chat["chat"]
    explore["explore<br/><i>首頁、搜尋、店家頁</i>"]
    timeoff["time_off"]
    settings["settings"]

    shop --> auth
    profile --> auth
    notifications --> auth
    mode --> auth
    mode --> shop
    booking --> auth
    booking --> shop
    booking --> explore
    booking -- "鈴鐺（ui）" --> notifications
    booking <-.-> calendar
    booking <-.-> chat
    calendar --> auth
    calendar --> shop
    chat --> auth
    chat --> shop
    chat --> mode
    explore --> auth
    explore --> chat
    explore -- "鈴鐺（ui）" --> notifications
    explore --> shop
    timeoff --> booking
    timeoff --> chat
    timeoff --> shop
    settings --> auth
    settings --> mode
    settings --> notifications
    settings --> shop
```

- **基礎層：** `auth`（目前登入者）與 `shop`（登入者的店家資料）在最底層，幾乎所有 feature 都依賴它們，它們不依賴其他 feature。
- **核心領域：** `booking` 是整個 App 的中心。`time_off` 沿用它的 Model 與列表項目，因為請假會取消預約。
- **虛線雙向箭頭：** 這不是循環邏輯。`booking` ↔ `calendar_sync`：預約詳情有「加入行事曆」，同步服務則要讀預約。`booking` ↔ `chat`：預約詳情可以開啟對話，聊天室也會顯示相關的預約。雙方都只 import 對方的 provider 或 Model，不 import 對方的畫面。

### 5.6 Provider 關係圖

```mermaid
flowchart LR
    subgraph Core["core（keepAlive）"]
        SC["supabaseClientProvider"]
        CL["clockProvider"]
        TE["telemetryProvider"]
        EL["externalLinksProvider<br/>shareGatewayProvider"]
    end

    subgraph Data["features/*/data（keepAlive）"]
        AR["authRepositoryProvider"]
        AU["authUserProvider<br/>（登入者 stream）"]
        PRF["myProfileProvider"]
        MD["currentAppModeProvider"]
        MS["myShopProvider"]
        XR["xRepositoryProvider<br/>booking、shop、chat、time_off…"]
        BRT["myBookingChangesProvider<br/>shopBookingChangesProvider<br/>（Realtime）"]
        CSC["calendarSyncControllerProvider"]
    end

    subgraph UI["features/*/ui（autoDispose）"]
        VM["xViewModelProvider<br/>每個畫面一個"]
    end

    RT["routerProvider"]

    SC --> AR --> AU
    SC --> XR
    SC --> BRT
    AU --> PRF
    AU --> MD
    MS --> MD
    XR --> MS
    AU --> CSC
    BRT --> CSC
    XR --> VM
    CL --> VM
    TE --> VM
    EL --> VM
    AU --> RT
    PRF --> RT
    MD --> RT
```

- **Repository 與共用狀態是 `keepAlive`。** ViewModel 是 `autoDispose`：離開畫面就釋放狀態，再次進入時重新載入。
- **所有和外界互動的東西都是 provider：** Supabase client、時鐘、telemetry、開啟網址、分享面板、手機行事曆（`calendarGatewayProvider`）與 FCM。測試只要覆寫需要的那幾個。
- **Router 不會重建。** `routerProvider` 監聽 `authUserProvider`、`myProfileProvider`、`currentAppModeProvider`，有變化時更新 `refreshListenable`，讓 GoRouter 重新執行 `redirect`，同時保留導航狀態。

### 5.7 路由與導航

路由路徑統一定義在 [`routes.dart`](app/lib/app/routes.dart)，與 [`docs/09-screens.md`](docs/09-screens.md) 的畫面編號一致。

| 區域 | 路由 |
|---|---|
| 入口 | `/`（啟動頁）、`/login`、`/login/verify`、`/login/reset-password`、`/onboarding/profile` |
| 客人 | `/home`、`/search`、`/shops/:id`、`/shops/:id/book`、`/shops/:id/book/confirm`、`/bookings`、`/bookings/:id`、`/bookings/:id/submitted` |
| 店家 | `/merchant/today`、`/merchant/bookings`、`/merchant/bookings/:id`、`/merchant/setup`、`/merchant/profile`、`/merchant/services`、`/merchant/hours`、`/merchant/rules`、`/merchant/time-off`、`/merchant/time-off/new`、`/merchant/blocks`、`/merchant/share` |
| 共用 | `/chats`、`/chats/:id`、`/notifications`、`/settings`、`/settings/profile`、`/settings/calendar`、`/settings/notifications`、`/settings/delete-account` |
| Deep link | `/s/:shareCode` → 查出店家後開啟 `/shops/:id` |

`appRedirect()` 是純函式，方便寫單元測試：

```mermaid
flowchart TD
    A{"已登入？"} -- "否" --> L["/login（含子頁）"]
    A -- "是" --> B{"個人資料已載入？"}
    B -- "否" --> S["/（啟動頁）"]
    B -- "是" --> C{"需要建立個人資料？"}
    C -- "是" --> O["/onboarding/profile"]
    C -- "否" --> D{"在入口頁？"}
    D -- "是" --> H["目前模式的首頁<br/>/home 或 /merchant/today"]
    D -- "否" --> E{"在另一個模式的分頁？"}
    E -- "是" --> H
    E -- "否" --> OK["留在原頁"]
```

使用者還在啟動頁或登入頁時，如果收到分享連結（`/s/...`）或點了通知，redirect 會先把目的地存進 `pendingRouteProvider`，等進入主畫面後再由 `PushHandler` 開啟。推播與 deep link 共用這個機制。

### 5.8 橫跨全域的機制

| 項目 | 做法 |
|---|---|
| **錯誤處理** | RPC 以 `P0001` 拋出錯誤碼，例如 `SLOT_UNAVAILABLE`。`AppException.from()` 把 Postgres、Auth、網路錯誤對應到 26 種 `AppErrorCode` 之一，`error_messages.dart` 再對應到 `app_zh.arb` 的繁中訊息。未知錯誤會回報到 Crashlytics。 |
| **時間** | 所有 `DateTime` 都是 UTC，顯示時一律轉成**店家**時區（`inShopTime`、`shopToday`、`shopDayStart`），格式 `M/d（E）HH:mm`。「現在」一律來自 `clockProvider`，測試可以固定時間。 |
| **Realtime** | Realtime 事件與推播內容都**只當作提示**。畫面一律重新查詢，不直接使用事件帶來的資料。 |
| **行事曆同步** | `CalendarSyncService` 是純 Dart 邏輯，透過 `CalendarGateway` 介面存取行事曆（App 中是 `PluginCalendarGateway`，測試中是假的實作）。確認的預約會寫入、取消的會刪除，使用者手動刪掉的事件不會再加回去。偏好存在手機本地。 |
| **Telemetry** | 以 `Telemetry` 介面包裝 Crashlytics 與 Analytics，只能記錄 `AnalyticsEvent` 中定義好的事件。 |
| **語系** | 所有介面文字都在 `lib/l10n/app_zh.arb`，key 加上功能前綴（`timeOffDeleteTitle`）。 |
| **環境** | `local`／`dev`／`prod`，以 Android flavor + 進入點 + `--dart-define-from-file=env/<env>.json` 區分。設定缺少或與進入點不符時，`Env.ensureValid` 會拒絕啟動。 |

## 後端重點

後端在 [`/supabase`](supabase/)：30 個 SQL migration、2 個 Edge Function、29 個 pgTAP 測試檔。

**預約狀態機**（[`docs/04`](docs/04-booking-state-machine.md)）。每個轉換都是一個 RPC 或 cron 函式，不在表中的轉換一律回傳 `INVALID_STATE`。

```mermaid
stateDiagram-v2
    [*] --> pending: 客人建立（create_booking）
    pending --> confirmed: 店家確認
    pending --> rejected: 店家拒絕
    pending --> expired: 期限內未回覆（cron）
    pending --> cancelled: 客人取消
    confirmed --> cancelled: 客人取消／店家取消（需原因）／請假
    confirmed --> completed: 結束時間到（cron）
    confirmed --> no_show: 店家標記
    completed --> no_show: 店家標記（48 小時內）
    rejected --> [*]
    expired --> [*]
    cancelled --> [*]
    no_show --> [*]
```

`pending` 與 `confirmed` 都會佔用時段。預約時間範圍上的 exclusion constraint 會拒絕同一家店重疊的預約，同時送出的請求也不例外。

**通知管線：**

```mermaid
flowchart LR
    RPC["RPC 改變預約狀態"] --> EV["booking_events"]
    EV -- "trigger" --> N["notifications<br/>（給對方）"]
    EV -- "trigger" --> M["messages<br/>（對話中的系統訊息）"]
    N -- "pg_net webhook" --> SP["Edge Function send-push"]
    SP --> D["devices → FCM token"]
    D --> F["FCM HTTP v1"]
    F -- "UNREGISTERED" --> X["刪除失效的 token"]
```

其他細節：

- **時段**對齊 30 分鐘格線。店家的規則（緩衝時間、最晚下單、確認期限、每日上限、可預約範圍）在建立預約時存成**快照**，之後修改規則不影響已成立的預約。
- **cron 函式接受 `p_now` 參數**，測試可以在固定時間執行。
- **刪除帳號**經由 Edge Function `delete-account`。需要剛輸入過 Email 驗證碼（檢查 JWT 的 `amr`），接著逐筆通知對方並移除未來的預約，同時關閉使用者的對話。

## 測試

| 層級 | 做法 |
|---|---|
| ViewModel 單元測試 | `ProviderContainer` 覆寫 provider，搭配假 Repository，不連網路 |
| Domain 邏輯 | 純 Dart 測試（時段時間軸、預約規則、行事曆同步、請假範圍、redirect 規則） |
| Widget 測試 | `ProviderScope(overrides)` + `MaterialApp.router` 搭配測試用 GoRouter，以 `Key('feature.thing')` 找元件 |
| 資料庫 | 每個 RPC、RLS policy、trigger、cron 函式都有 pgTAP 測試（`supabase test db`） |
| CI | [`.github/workflows/app.yml`](.github/workflows/app.yml)：`build_runner` → `dart format --set-exit-if-changed` → `flutter analyze` → `flutter test` |

假 Repository 的寫法（[`test/helpers/fake_time_off_repository.dart`](app/test/helpers/fake_time_off_repository.dart)）：

```dart
class FakeTimeOffRepository implements TimeOffRepository {
  List<TimeOff> items;
  AppException? nextError;      // 讓下一次呼叫失敗
  final calls = <String>[];     // 記錄呼叫，例如 'delete:<id>'
  // ...每個方法都在記憶體中實作
}
```

典型的 ViewModel 測試：

```dart
final container = ProviderContainer(
  overrides: [
    timeOffRepositoryProvider.overrideWithValue(fakeTimeOff),
    shopRepositoryProvider.overrideWithValue(fakeShop),
    clockProvider.overrideWithValue(() => now), // 台北 11/12（四）09:00
  ],
  retry: (_, _) => null,
);
container.listen(timeOffListViewModelProvider, (_, _) {}); // 讓 autoDispose 的 provider 保持存活
await container.read(timeOffListViewModelProvider.future);
```

## 在本機執行

需要：Flutter 3.47 以上、Docker、Supabase CLI。

```bash
# 1. 後端：本機 Supabase，套用全部 migration 與假資料
supabase start
supabase db reset
supabase test db                 # pgTAP 測試

# 2. App
cd app
cp env/example.json env/local.json   # 填入本機 Supabase 的 URL／anon key
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter test
flutter run --flavor dev -t lib/main_dev.dart --dart-define-from-file=env/local.json
```

推播與 Crashlytics 需要自己的 Firebase 專案（`google-services.json`／`GoogleService-Info.plist` 不進版控）。沒有的話 App 仍可執行，只是沒有推播。測試帳號見 [`supabase/seed.sql`](supabase/seed.sql)。

## 規格文件

所有規則都在實作前寫成規格。

| 文件 | 內容 |
|---|---|
| [00 交接紀錄](docs/00-handoff.md) | 重要決策與原因、目前進度 |
| [01 功能需求與商業規則](docs/01-requirements.md) | 所有功能與規則 |
| [02 系統架構](docs/02-architecture.md) | 各元件分工、環境、部署、套件 |
| [03 資料庫結構](docs/03-database.md) | 資料表、約束、索引、RLS |
| [04 預約狀態機](docs/04-booking-state-machine.md) | 狀態、轉換、副作用 |
| [05 時段計算](docs/05-slot-algorithm.md) | 演算法與邊界案例 |
| [06 後端函式規格](docs/06-backend-functions.md) | RPC、Edge Functions、排程、錯誤碼 |
| [07 通知與行事曆](docs/07-notifications-calendar.md) | 推播、通知中心、行事曆同步 |
| [08 對話與請假](docs/08-chat-and-time-off.md) | 對話與請假流程 |
| [09 畫面清單](docs/09-screens.md) | 客人端、店家端所有畫面、路由、deep link |
| [10 開發任務](docs/10-dev-tasks.md) | 里程碑與任務拆分 |
| [11 待決事項](docs/11-open-questions.md) | 開發過程中的決定 |

AI 開發守則：[`CLAUDE.md`](CLAUDE.md) 與 [`.claude/skills/`](.claude/skills/)（`flutter-dev`、`supabase-dev`、`git-workflow`）。

## 專案狀態

本專案**在上架前停止，保留作為作品集**（2026 年 12 月）。

| 里程碑 | 狀態 |
|---|---|
| M1～M4 骨架、資料庫與帳號、店家設定、時段與預約 | 完成 |
| M5 通知與排程 | 完成（Android 真機驗證） |
| M6 行事曆同步 | 完成（Android 真機驗證） |
| M7 對話與請假 | 完成（Android 真機驗證） |
| M8.1～8.5 網站、分享頁與 deep link、刪除帳號、Crashlytics | 完成 |
| iOS | 已設定 Universal Links；Apple 登入、APNs、iOS flavor 未完成 |
| M8.6～8.8 商店素材、正式環境、TestFlight／Google Play 測試 | 不進行 |
| M9 實際店家試營運 | 不進行 |
