---
name: flutter-dev
description: AnyBooking App（/app）的 Flutter 寫法與架構慣例：MVVM 分層、Repository、ViewModel、View、freezed Model、文字、時間、測試。在 /app 新增或修改 Dart 程式（畫面、ViewModel、Repository、Model、測試）之前使用。
---

# AnyBooking Flutter 慣例

規則的依據是 `docs/02-architecture.md §4.1`（MVVM）與 `§5`（套件）；路由路徑以 `docs/09-screens.md` 為準。本檔只整理「照這個專案的寫法怎麼做」。與 docs 不一致時以 docs 為準，並停下來詢問。

新功能的骨架程式在同資料夾的 `templates.md`，需要時再讀。

## 分層與檔案

```
lib/
  app/        router（routes.dart 的 Routes 常數）、theme、bootstrap
  core/       error、time、format、widgets、telemetry、supabase、launch
  features/<name>/
    data/     <name>_repository.dart — 唯一呼叫 Supabase 的地方
    domain/   freezed Model（不依賴 Flutter、Supabase）
    ui/<畫面>/ <畫面>_view.dart、<畫面>_view_model.dart、該畫面專用 widget
test/
  helpers/    fake_<name>_repository.dart
  features/<name>/
```

| 層 | 做 | 不做 |
|---|---|---|
| View | 顯示狀態、把操作轉成 ViewModel 方法、導航、對話框 | 商業邏輯、呼叫 Repository／Supabase |
| ViewModel | 畫面狀態（含錯誤）、處理操作、組合多個 Repository | 碰 `BuildContext`／widget、呼叫 Supabase |
| Repository | 查表／RPC、JSON ↔ Model、錯誤轉成 `AppException` | 持有畫面狀態 |
| Model | 不可變資料 | 依賴 Flutter／Supabase |

一個畫面一組 View + ViewModel。跨畫面共用的狀態（例如登入者 `authUserProvider`）放在 Repository 旁的 provider。

## Model（domain/）

- `@freezed abstract class X with _$X`，加上 `factory X.fromJson`。`part 'x.freezed.dart'; part 'x.g.dart';`
- `build.yaml` 已設定 `field_rename: snake`：Dart 欄位用 camelCase，自動對應資料庫的 snake_case，不用寫 `@JsonKey(name:)`
- 選填字串的預設值用 `@Default('')`；說明欄位意義的 `///` 註解寫中文
- 範例：`lib/features/time_off/domain/time_off.dart`

## Repository（data/）

- `abstract interface class XRepository`（給測試替換）+ `class SupabaseXRepository implements XRepository`
- 每個方法都包 `_guard(() async { … })`：catch 後 `throw AppException.from(e)`，畫面只會看到 `AppErrorCode`
- 查表時 `select('id, starts_at, …')` 明列欄位，不寫 `select()`。新增查詢時想一下：別的使用者能不能透過它讀到不該看的資料（RLS）
- 有商業規則的寫入（bookings、time_off、messages 系統訊息、notifications）**只能** `_client.rpc(...)`，參數名 `p_xxx`
- 時間參數一律 `t.toUtc().toIso8601String()`；日期參數用 `dateParam(date)`（`core/time/shop_time.dart`）
- Provider：`@Riverpod(keepAlive: true) XRepository xRepository(Ref ref) => SupabaseXRepository(ref.watch(supabaseClientProvider));`
- 範例：`lib/features/time_off/data/time_off_repository.dart`

## ViewModel（ui/<畫面>/）

- `@riverpod class XViewModel extends _$XViewModel`；需要載入資料就用 `Future<XState> build()`（AsyncNotifier）
- State 用 freezed，操作失敗的錯誤放在 `AppErrorCode? error` 欄位，畫面繼續顯示原資料。只有 `build()` 失敗才走 `AsyncError`
- 操作方法的固定寫法：
  ```dart
  final current = state.value;
  if (current == null) return;
  try {
    await ref.read(xRepositoryProvider).doIt(...);
    if (!ref.mounted) return;           // await 之後一定先檢查
    state = AsyncData(current.copyWith(..., error: null));
  } on AppException catch (e) {
    if (ref.mounted) state = AsyncData(current.copyWith(error: e.code));
  }
  ```
- 需要回報結果給 View（例如成功後要跳頁）就回傳 `bool` 或 enum，View 依結果導航
- 操作後要重新載入：`ref.invalidateSelf(); await future;`。**一定要 `await future`**，否則重新載入完成前，下一個操作讀到的 `state.value` 還是舊資料，會把新資料蓋掉（範例：`calendar_settings_view_model.dart` 的 `setAutoSync`）
- 在 `build()` 裡用 `ref.read(...Provider)` 取 Repository；要跟著變的才用 `ref.watch`
- 現在時間：`ref.read(clockProvider)()`，不直接呼叫 `DateTime.now()`，測試才能固定時間
- 店家端取自己的店：`fetchMyShopOrThrow(ref)`（`features/shop/data/shop_repository.dart`）
- 事件分析：`ref.read(telemetryProvider).logEvent(AnalyticsEvent.x, {...})`（`docs/02 §9`，只有定義好的事件）
- 不 import `package:flutter/material.dart`（`foundation.dart` 可以）
- 範例：`lib/features/time_off/ui/list/time_off_list_view_model.dart`

## View（ui/<畫面>/）

- `ConsumerWidget`。需要 controller 或焦點時才用 `ConsumerStatefulWidget`
- 狀態顯示固定用 switch：
  ```dart
  body: switch (ref.watch(xViewModelProvider)) {
    AsyncData(:final value) => …,
    AsyncError(:final error) => LoadErrorView(error: error, onRetry: () => ref.invalidate(xViewModelProvider)),
    _ => const Center(child: CircularProgressIndicator()),
  },
  ```
- 列表加 `RefreshIndicator(onRefresh: () => ref.refresh(xViewModelProvider.future))`
- 操作錯誤：`value.error?.message(l10n)`（`core/error/error_messages.dart`）
- 測試要找的元件加 `Key('feature.thing')`，例如 `Key('timeOff.add')`、`Key('timeOff.${t.id}.delete')`
- 導航：`context.push(Routes.x)`／`context.go(...)`。新路由要加在 `app/routes.dart`、`app/router.dart`，路徑照 `docs/09`
- 按鈕讀取中用 `ButtonSpinner`（`core/widgets/async_widgets.dart`）
- 範例：`lib/features/time_off/ui/list/time_off_list_view.dart`

## 文字（zh-TW）

- 所有介面文字放在 `lib/l10n/app_zh.arb`，不寫死在 widget 裡。key 用「功能前綴 + camelCase」，例如 `timeOffDeleteTitle`；有參數時加 `@key` 的 `placeholders`
- 取用：`final l10n = AppLocalizations.of(context);`。改了 arb 要重新產生：`flutter gen-l10n`（`flutter run`／`flutter test` 也會自動產生）
- 新的錯誤碼：先確認 `docs/06 §1` 有，再加到 `AppErrorCode`（`core/error/app_error_code.dart`）、`error_messages.dart` 與 arb

## 時間

- 資料一律是 UTC 的 `DateTime`；**顯示一律轉成店家時區**：`inShopTime(t, shop.timezone)`
- 顯示格式：`dateTimeText(t, l10n)` → `M/d（E）HH:mm`；`dateWithWeekday`、`hm`（`core/format/date_text.dart`）
- 店家的「今天」：`shopToday(now, timezone)`；某天 00:00 的時間點：`shopDayStart(date, timezone)`

## 其他原則

- 推播只是提示：進入畫面一律重新查詢，不信任推播帶來的資料
- 需要新套件時先說明原因、確認 pub.dev 仍有維護，再加入，並更新 `docs/02 §5`
- 外部連結、撥號、地圖用 `externalLinksProvider`（`core/launch/external_links.dart`），測試用 `FakeExternalLinks`

## 測試

- 業務邏輯與每個 ViewModel 都要有單元測試，用假 Repository，不連 Supabase
- 假 Repository：`test/helpers/fake_<name>_repository.dart`，`implements XRepository`，資料存在記憶體；`AppException? nextError` 讓下一次呼叫失敗；`final calls = <String>[]` 記錄呼叫（例如 `'delete:$id'`）。範例：`test/helpers/fake_time_off_repository.dart`
- ViewModel 測試：
  ```dart
  container = ProviderContainer(overrides: [...], retry: (_, _) => null);
  container.listen(xViewModelProvider, (_, _) {});   // 讓 autoDispose 的 provider 保持存活
  await container.read(xViewModelProvider.future);
  ```
- **先 `await state()` 再呼叫操作**：第一次載入完成前 `state.value` 是 null，操作會直接 return
- `setUp` 建立 container 並 `listen` 之後，ViewModel 在測試本體開始前就已載入；之後才改假 Repository 的資料不會反映。資料要在建立 container 前放好，或用 ViewModel 的操作建立
- 常用覆寫：`xRepositoryProvider.overrideWithValue(fake)`、`clockProvider.overrideWithValue(() => now)`、`telemetryProvider.overrideWithValue(FakeTelemetry())`、`authRepositoryProvider.overrideWithValue(FakeAuthRepository(signedInAs: …))`
- 測試的「現在」用固定的 UTC 時間，並註明店家時間，例如 `/// 台北 11/12（四）09:00`
- Widget 測試：`ProviderScope(overrides:) + MaterialApp.router(locale: appLocale, localizationsDelegates: [...])` 加上測試用的 GoRouter。範例：`test/features/time_off/time_off_screens_test.dart` 的 `pump()`
- 測試名稱用英文描述行為

## 完成前（在 /app 執行）

```bash
dart run build_runner build --delete-conflicting-outputs   # 改了 freezed／riverpod／json
dart format lib test
flutter analyze
flutter test
```

CI（`.github/workflows/app.yml`）會檢查格式、analyze 與測試；`*.g.dart`、`*.freezed.dart` 不進版控。
