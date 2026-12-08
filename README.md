# AnyBooking

**English** | [繁體中文](README.zh-TW.md)

A booking app for barbers and independent shops and their regular customers. Customers pick an open time slot and send a booking request. The shop confirms it, both sides get a push notification, and the booking can be added to the phone's calendar automatically.

Built with **Flutter** (iOS / Android) and **Supabase** (PostgreSQL, RPC, RLS, Realtime, Edge Functions, pg_cron).

> **Portfolio project.** Development is finished up to release preparation and has been verified on real Android devices. The app was never published to the stores. See [Project status](#project-status).

---

## Contents

1. [Screenshots](#screenshots)
2. [Highlights](#highlights)
3. [Tech stack](#tech-stack)
4. [System architecture](#system-architecture)
5. [Flutter architecture](#flutter-architecture)
   - [Folder structure](#51-folder-structure)
   - [MVVM layers](#52-mvvm-layers)
   - [Data flow of one action](#53-data-flow-of-one-action)
   - [App startup and app-wide components](#54-app-startup-and-app-wide-components)
   - [Feature dependencies](#55-feature-dependencies)
   - [Provider graph](#56-provider-graph)
   - [Routing and navigation](#57-routing-and-navigation)
   - [Cross-cutting concerns](#58-cross-cutting-concerns)
6. [Backend highlights](#backend-highlights)
7. [Testing](#testing)
8. [Running locally](#running-locally)
9. [Documentation](#documentation)
10. [Project status](#project-status)

---

## Screenshots

<!-- TODO: add screenshots to docs/screenshots/ and replace the placeholders below -->

| Customer: shop page | Customer: pick a slot | Customer: my bookings |
|:---:|:---:|:---:|
| _coming soon_<br>`docs/screenshots/shop-page.png` | _coming soon_<br>`docs/screenshots/slot-picker.png` | _coming soon_<br>`docs/screenshots/my-bookings.png` |
| **Shop: today** | **Chat** | **Shop: share QR code** |
| _coming soon_<br>`docs/screenshots/merchant-today.png` | _coming soon_<br>`docs/screenshots/chat-room.png` | _coming soon_<br>`docs/screenshots/share-shop.png` |

## Highlights

- **Strict MVVM with Riverpod.** Every screen is a View plus a ViewModel. Repositories are the only code that talks to Supabase, and every Repository is an interface with a fake implementation for tests. The app has 156 hand-written Dart source files, 46 test files and 21 fake repositories or gateways.
- **Business rules live in the database.** Writes that have rules (create, confirm or cancel a booking, take time off) go through PostgreSQL RPC functions in a single transaction. Row Level Security limits what each user can read. An exclusion constraint makes double booking impossible at the database level. There are 30 migrations and 29 pgTAP test files.
- **Event-driven notifications.** A state change writes a `booking_events` row. Triggers then write the in-app notification and a system chat message, and a webhook calls an Edge Function that sends the FCM push.
- **Real-time updates.** Booking lists, chat and notification badges update through Supabase Realtime. Bookings are written to the phone's calendar silently, and the calendar is re-synced whenever the app returns to the foreground.
- **Deep links.** Each shop has a share page at `https://anybooking.page/s/<code>`. Android App Links and iOS Universal Links open it directly in the app, and the shop can share it as a QR code card.
- **Spec-first, AI-assisted workflow.** Every rule is written in `docs/` before it is coded. Claude Code was the main implementer under the rules in `CLAUDE.md` and `.claude/skills/`, and the developer reviewed the changes and tested on real devices.

## Tech stack

| Area | Technology |
|---|---|
| App | Flutter 3.47, Dart 3.13 |
| State management / DI | `flutter_riverpod` 3 + `riverpod_generator` (code-generated providers) |
| Navigation | `go_router` 18 (`StatefulShellRoute`, redirect guards) |
| Models | `freezed` + `json_serializable` (immutable models, snake_case JSON) |
| Backend | Supabase: Auth (Email OTP, Google), PostgreSQL + RLS, RPC, Realtime, Storage, Edge Functions (TypeScript), pg_cron, pg_net |
| Push / monitoring | Firebase Cloud Messaging, Crashlytics, Analytics |
| Device integration | `device_calendar_plus`, `flutter_local_notifications`, `share_plus`, `gal`, `qr_flutter`, `image_picker` |
| Website | Static HTML/CSS on Cloudflare Pages (share pages, privacy policy, `assetlinks.json`, `apple-app-site-association`) |
| CI | GitHub Actions: code generation, format check, `flutter analyze`, `flutter test` |
| Localization | Traditional Chinese (zh-TW) via `flutter gen-l10n` |

## System architecture

```mermaid
flowchart TB
    subgraph App["Flutter app (iOS / Android)"]
        UI["Views + ViewModels"]
        Repo["Repositories"]
        FCMClient["firebase_messaging"]
        Cal["Device calendar"]
    end

    subgraph Supabase
        Auth["Auth<br/>Email OTP / Google"]
        DB[("PostgreSQL<br/>tables + RLS")]
        RPC["RPC functions<br/>(all writes with rules)"]
        Trg["Triggers<br/>events → notifications, system messages"]
        Cron["pg_cron<br/>expire / complete / remind"]
        RT["Realtime"]
        Storage["Storage<br/>shop photos, avatars"]
        EF["Edge Functions<br/>send-push, delete-account"]
    end

    FCM["Firebase Cloud Messaging"]

    subgraph Web["Static website (Cloudflare Pages)"]
        Share["/s/:shareCode<br/>shop share page"]
        WellKnown["/.well-known/<br/>assetlinks.json, AASA"]
    end

    UI --> Repo
    Repo -- "select (RLS)" --> DB
    Repo -- "rpc()" --> RPC
    Repo --> Auth
    Repo --> Storage
    Repo -- "delete account" --> EF
    RPC --> DB
    DB --> Trg
    Cron --> DB
    Trg -- "INSERT notifications<br/>(pg_net webhook)" --> EF
    EF --> FCM --> FCMClient
    DB -- "changes" --> RT -- "hint: re-fetch" --> Repo
    UI -. "silent write" .-> Cal
    Share -. "App Links / Universal Links" .-> App
```

**Who does what:**

| Kind of operation | How | Examples |
|---|---|---|
| Plain reads | The app queries tables directly; RLS limits the rows | Shop info, services, my bookings |
| Writes to your own data with no rules | The app writes to tables directly; RLS limits the rows | Profile, services, business hours |
| **Writes with business rules** | **RPC only.** The app cannot INSERT/UPDATE/DELETE these tables | Create / confirm / cancel booking, time off |
| External services | Edge Function | FCM push, account deletion |
| Scheduled work | pg_cron calling SQL functions | Expire pending bookings, mark completed, reminders |

## Flutter architecture

The app follows the MVVM pattern from the [official Flutter architecture guide](https://docs.flutter.dev/app-architecture). ViewModels are Riverpod `Notifier` / `AsyncNotifier` classes generated with `@riverpod`. Riverpod is also the dependency-injection container, which is what makes every layer replaceable in tests.

### 5.1 Folder structure

```
app/lib/
├── main_dev.dart / main_prod.dart   Entry points; both call bootstrap() with the expected environment
├── app/                             App-level wiring
│   ├── bootstrap.dart               Env check, Supabase / Firebase init, runApp(ProviderScope)
│   ├── app.dart                     MaterialApp.router, theme, locale, app-wide hosts
│   ├── router.dart / routes.dart    GoRouter config, redirect rules, route constants
│   ├── app_shell.dart               Bottom navigation (customer vs. shop mode)
│   ├── push_handler.dart            Foreground banners and tap-to-open for push and links
│   └── pending_route.dart           Destination remembered while the user is signing in
├── core/                            Shared, feature-independent code
│   ├── config/                      Env (from --dart-define-from-file)
│   ├── error/                       AppException, AppErrorCode, user-facing messages
│   ├── time/                        clockProvider, shop time zone helpers
│   ├── format/                      Date / duration text
│   ├── supabase/                    supabaseClientProvider
│   ├── telemetry/                   Crashlytics + Analytics behind a Telemetry interface
│   ├── launch/                      External links, share sheet / photo album gateway
│   └── widgets/                     Loading / error widgets
├── features/<name>/                 One folder per feature
│   ├── data/                        <name>_repository.dart: the only place that calls Supabase
│   ├── domain/                      freezed models and pure Dart logic (no Flutter, no Supabase)
│   └── ui/<screen>/                 <screen>_view.dart + <screen>_view_model.dart + screen widgets
└── l10n/                            app_zh.arb (all UI text)
```

Features: `auth`, `profile`, `mode` (customer / shop mode), `shop` (shop setup), `explore` (home, search, shop page, share links), `booking` (slots, booking flow, booking lists for both sides), `calendar_sync`, `notifications`, `chat`, `time_off`, `settings`.

### 5.2 MVVM layers

```mermaid
flowchart LR
    View["<b>View</b><br/>ConsumerWidget<br/>*_view.dart"]
    VM["<b>ViewModel</b><br/>@riverpod AsyncNotifier<br/>*_view_model.dart"]
    RepoI["<b>Repository</b><br/>abstract interface class<br/>data/*_repository.dart"]
    RepoImpl["SupabaseXRepository"]
    Fake["FakeXRepository<br/>(tests)"]
    SB[("Supabase")]
    Model["<b>Model</b><br/>freezed, domain/"]

    View -- "calls methods" --> VM
    VM -- "state (AsyncValue)" --> View
    VM -- "ref.read(xRepositoryProvider)" --> RepoI
    RepoImpl -. implements .-> RepoI
    Fake -. implements .-> RepoI
    RepoImpl -- "select / rpc" --> SB
    RepoI -- returns --> Model
    VM -- holds --> Model
```

| Layer | Responsible for | Must not |
|---|---|---|
| **View** (`*_view.dart`) | Rendering the ViewModel's state, turning user input into ViewModel calls, navigation, dialogs | Contain business logic, call a Repository or Supabase |
| **ViewModel** (`*_view_model.dart`) | Screen state (loading / error / data), handling actions, combining several Repositories | Use `BuildContext` or widgets, call Supabase, import `material.dart` |
| **Repository** (`data/`) | Table queries and RPC calls, JSON ↔ Model, converting every error to `AppException` | Hold screen state |
| **Model** (`domain/`) | Immutable data (freezed) and pure business logic | Depend on Flutter or Supabase |

Rules that keep the layers honest:

- **One View + one ViewModel per screen.** State shared across screens (signed-in user, current mode) lives in providers next to the Repository.
- **Repositories are interfaces.** `abstract interface class TimeOffRepository` is implemented by `SupabaseTimeOffRepository` in the app and by `FakeTimeOffRepository` in tests.
- **A single error type.** Each Repository method is wrapped in `_guard()`, which turns Postgres, Auth and network errors into `AppException(AppErrorCode)`. ViewModels catch only that one type.
- **Action errors do not replace the screen.** Only a failed `build()` becomes `AsyncError`. A failed action (delete, confirm, ...) keeps the data on screen and stores `AppErrorCode? error` in the state.

### 5.3 Data flow of one action

Deleting a time-off entry on the shop's time-off list (`features/time_off`):

```mermaid
sequenceDiagram
    actor User
    participant V as TimeOffListView
    participant VM as TimeOffListViewModel
    participant R as TimeOffRepository
    participant DB as Supabase (RLS)

    Note over VM: build(): fetchMyShopOrThrow → fetchUpcoming → AsyncData(state)
    User->>V: tap delete
    V->>VM: delete(id)
    VM->>R: delete(id)
    R->>DB: DELETE time_off WHERE id = …
    alt RLS allows (owner, not started)
        DB-->>R: ok
        R-->>VM: done
        VM->>VM: if (!ref.mounted) return
        VM-->>V: AsyncData(items without id, error: null)
    else any error
        DB-->>R: PostgrestException / network error
        R-->>VM: throw AppException(code)
        VM-->>V: AsyncData(same items, error: code)
        V->>User: show error.message(l10n)
    end
```

The Repository ([`time_off_repository.dart`](app/lib/features/time_off/data/time_off_repository.dart)): plain reads go to the table, writes with rules go to an RPC.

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
            .select('id, starts_at, ends_at, reason') // columns listed explicitly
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

The ViewModel ([`time_off_list_view_model.dart`](app/lib/features/time_off/ui/list/time_off_list_view_model.dart)): every action follows the same shape.

```dart
@riverpod
class TimeOffListViewModel extends _$TimeOffListViewModel {
  @override
  Future<TimeOffListState> build() async {
    final shop = await fetchMyShopOrThrow(ref);
    final items = await ref
        .read(timeOffRepositoryProvider)
        .fetchUpcoming(shop.id, now: ref.read(clockProvider)()); // injectable clock
    return TimeOffListState(timezone: shop.timezone, items: items);
  }

  Future<void> delete(String timeOffId) async {
    final current = state.value;
    if (current == null) return;
    try {
      await ref.read(timeOffRepositoryProvider).delete(timeOffId);
      if (!ref.mounted) return; // always check after await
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

The View switches on the `AsyncValue`:

```dart
body: switch (ref.watch(timeOffListViewModelProvider)) {
  AsyncData(:final value) => /* list, value.error?.message(l10n) */,
  AsyncError(:final error) => LoadErrorView(error: error, onRetry: ...),
  _ => const Center(child: CircularProgressIndicator()),
},
```

### 5.4 App startup and app-wide components

```mermaid
flowchart TB
    Main["main_dev.dart / main_prod.dart"] --> Boot["bootstrap(expectedEnv)"]
    Boot --> E["Env.ensureValid<br/>(settings must match the entry point)"]
    Boot --> S["Supabase.initialize"]
    Boot --> P["PushSetup.initialize<br/>(Firebase, FCM, local notifications)"]
    Boot --> T["TelemetrySetup.initialize<br/>(Crashlytics, Analytics)"]
    Boot --> Scope["runApp(ProviderScope)"]
    Scope --> App["AnyBookingApp"]
    App -. watches .-> PR["pushRegistrationProvider<br/>register FCM token after sign-in"]
    App -. watches .-> TU["telemetryUserSyncProvider<br/>user ID for crash reports"]
    App --> MAR["MaterialApp.router<br/>zh-TW, light / dark theme"]
    MAR -- builder --> CSH["CalendarSyncHost<br/>sync on start, on booking change,<br/>on resume"]
    CSH --> PH["PushHandler<br/>foreground banner, tap → route,<br/>cold start, share links"]
    PH --> Router["routerProvider (GoRouter)"]
    Router --> Entry["Splash / Login / Onboarding"]
    Router --> Shell["AppShell (StatefulShellRoute)"]
    Shell --> Cust["Customer tabs<br/>Home · My bookings · Chats · Settings"]
    Shell --> Shop["Shop tabs<br/>Today · Bookings · Chats · Settings"]
```

- `CalendarSyncHost` and `PushHandler` wrap the whole navigator through `MaterialApp.router`'s `builder`, so they live for the whole session regardless of which screen is open.
- `AppShell` holds six branches (customer: home, my bookings; shop: today, bookings; shared: chats, settings) and shows four of them depending on the current mode, so switching mode keeps each tab's navigation stack.

### 5.5 Feature dependencies

This graph was produced from the actual `import` statements between feature folders. An arrow means "imports from". Features only import another feature's `data` (providers) and `domain` (models). The exceptions are two shared UI pieces: the notification bell, and the booking tile used by the time-off screens.

```mermaid
flowchart BT
    auth["auth<br/><i>sign-in, authUserProvider</i>"]
    shop["shop<br/><i>shop setup, myShop</i>"]
    mode["mode<br/><i>customer / shop mode</i>"]
    profile["profile"]
    notifications["notifications<br/><i>FCM, notification center</i>"]
    booking["booking<br/><i>slots, booking flow, lists</i>"]
    calendar["calendar_sync"]
    chat["chat"]
    explore["explore<br/><i>home, search, shop page</i>"]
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
    booking -- "bell (ui)" --> notifications
    booking <-.-> calendar
    booking <-.-> chat
    calendar --> auth
    calendar --> shop
    chat --> auth
    chat --> shop
    chat --> mode
    explore --> auth
    explore --> chat
    explore -- "bell (ui)" --> notifications
    explore --> shop
    timeoff --> booking
    timeoff --> chat
    timeoff --> shop
    settings --> auth
    settings --> mode
    settings --> notifications
    settings --> shop
```

- **Foundation:** `auth` (who is signed in) and `shop` (the signed-in shop's data) sit at the bottom. Almost everything depends on them, and they depend on nothing else.
- **Core domain:** `booking` is the center of the app. `time_off` reuses its models and tiles because time off cancels bookings.
- **Dotted two-way edges:** these are not circular logic. `booking` ↔ `calendar_sync`: the booking detail screen offers "add to calendar", and the sync service reads bookings. `booking` ↔ `chat`: the booking detail screen opens the conversation, and the chat screen shows the related booking. Each side imports only the other side's provider or model, never its screens.

### 5.6 Provider graph

```mermaid
flowchart LR
    subgraph Core["core (keepAlive)"]
        SC["supabaseClientProvider"]
        CL["clockProvider"]
        TE["telemetryProvider"]
        EL["externalLinksProvider<br/>shareGatewayProvider"]
    end

    subgraph Data["features/*/data (keepAlive)"]
        AR["authRepositoryProvider"]
        AU["authUserProvider<br/>(stream of signed-in user)"]
        PRF["myProfileProvider"]
        MD["currentAppModeProvider"]
        MS["myShopProvider"]
        XR["xRepositoryProvider<br/>booking, shop, chat, time_off, ..."]
        BRT["myBookingChangesProvider<br/>shopBookingChangesProvider<br/>(Realtime)"]
        CSC["calendarSyncControllerProvider"]
    end

    subgraph UI["features/*/ui (autoDispose)"]
        VM["xViewModelProvider<br/>one per screen"]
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

- **Repositories and shared state are `keepAlive`.** ViewModels are `autoDispose`, so leaving a screen frees its state and opening it again loads fresh data.
- **Everything that touches the outside world is a provider:** the Supabase client, the clock, telemetry, URL launching, the share sheet, the device calendar (`calendarGatewayProvider`) and FCM. A test overrides exactly the ones it needs.
- **The router does not rebuild.** `routerProvider` listens to `authUserProvider`, `myProfileProvider` and `currentAppModeProvider` and bumps a `refreshListenable`, so GoRouter re-runs `redirect` but keeps the navigation state.

### 5.7 Routing and navigation

Route paths are defined once in [`routes.dart`](app/lib/app/routes.dart) and match the screen IDs in [`docs/09-screens.md`](docs/09-screens.md).

| Area | Routes |
|---|---|
| Entry | `/` (splash), `/login`, `/login/verify`, `/login/reset-password`, `/onboarding/profile` |
| Customer | `/home`, `/search`, `/shops/:id`, `/shops/:id/book`, `/shops/:id/book/confirm`, `/bookings`, `/bookings/:id`, `/bookings/:id/submitted` |
| Shop | `/merchant/today`, `/merchant/bookings`, `/merchant/bookings/:id`, `/merchant/setup`, `/merchant/profile`, `/merchant/services`, `/merchant/hours`, `/merchant/rules`, `/merchant/time-off`, `/merchant/time-off/new`, `/merchant/blocks`, `/merchant/share` |
| Shared | `/chats`, `/chats/:id`, `/notifications`, `/settings`, `/settings/profile`, `/settings/calendar`, `/settings/notifications`, `/settings/delete-account` |
| Deep link | `/s/:shareCode` → resolves the shop and opens `/shops/:id` |

`appRedirect()` is a pure function, which keeps it easy to unit test:

```mermaid
flowchart TD
    A{"Signed in?"} -- no --> L["/login (and its sub-pages)"]
    A -- yes --> B{"Profile loaded?"}
    B -- no --> S["/ (splash)"]
    B -- yes --> C{"Needs onboarding?"}
    C -- yes --> O["/onboarding/profile"]
    C -- no --> D{"On an entry route?"}
    D -- yes --> H["Home of current mode<br/>/home or /merchant/today"]
    D -- no --> E{"On the other mode's tab?"}
    E -- yes --> H
    E -- no --> OK["stay"]
```

If a share link (`/s/...`) or a tapped notification arrives while the user is still on splash or login, the redirect stores it in `pendingRouteProvider`. `PushHandler` opens it once the user reaches the main screen. Push and deep links use this same mechanism.

### 5.8 Cross-cutting concerns

| Concern | How it works |
|---|---|
| **Errors** | RPCs raise `P0001` with a code such as `SLOT_UNAVAILABLE`. `AppException.from()` maps Postgres, Auth and network errors to one of 26 `AppErrorCode` values. `error_messages.dart` maps each code to zh-TW text in `app_zh.arb`. Unknown errors are reported to Crashlytics. |
| **Time** | All `DateTime`s are UTC. They are shown in the **shop's** time zone (`inShopTime`, `shopToday`, `shopDayStart`) as `M/d（E）HH:mm`. "Now" always comes from `clockProvider`, so tests can freeze time. |
| **Realtime** | Realtime events and push payloads are treated as **hints only**. The screen always re-fetches, so it never trusts data from the event itself. |
| **Calendar sync** | `CalendarSyncService` is pure Dart logic behind a `CalendarGateway` interface (`PluginCalendarGateway` in the app, a fake in tests). It adds confirmed bookings, removes cancelled ones, and doesn't re-add an event the user deleted by hand. Preferences are stored on the device. |
| **Telemetry** | A `Telemetry` interface over Crashlytics and Analytics. Only the events defined in `AnalyticsEvent` can be logged. |
| **Localization** | Every UI string is in `lib/l10n/app_zh.arb`. Keys use a feature prefix (`timeOffDeleteTitle`). |
| **Environments** | `local` / `dev` / `prod`, selected by Android flavor + entry point + `--dart-define-from-file=env/<env>.json`. `Env.ensureValid` refuses to start if settings are missing or belong to another environment. |

## Backend highlights

The backend is in [`/supabase`](supabase/): 30 SQL migrations, 2 Edge Functions and 29 pgTAP test files.

**Booking state machine** ([`docs/04`](docs/04-booking-state-machine.md)). Every transition is an RPC or a cron function, and any other transition fails with `INVALID_STATE`.

```mermaid
stateDiagram-v2
    [*] --> pending: customer creates (create_booking)
    pending --> confirmed: shop confirms
    pending --> rejected: shop rejects
    pending --> expired: no reply before deadline (cron)
    pending --> cancelled: customer cancels
    confirmed --> cancelled: customer cancels / shop cancels (reason required) / time off
    confirmed --> completed: end time passed (cron)
    confirmed --> no_show: shop marks
    completed --> no_show: shop marks (within 48h)
    rejected --> [*]
    expired --> [*]
    cancelled --> [*]
    no_show --> [*]
```

`pending` and `confirmed` both hold the time slot. An exclusion constraint on the booking time range rejects overlapping bookings for the same shop, even under concurrent requests.

**Notification pipeline:**

```mermaid
flowchart LR
    RPC["RPC changes booking state"] --> EV["booking_events"]
    EV -- trigger --> N["notifications<br/>(for the other party)"]
    EV -- trigger --> M["messages<br/>(system message in chat)"]
    N -- "pg_net webhook" --> SP["Edge Function send-push"]
    SP --> D["devices → FCM tokens"]
    D --> F["FCM HTTP v1"]
    F -- "UNREGISTERED" --> X["delete stale token"]
```

Other details:

- **Slots** are aligned to a 30-minute grid. The shop's rules (buffer, cut-off, confirmation deadline, daily limit, booking window) are saved as a **snapshot** on each booking, so later changes to the rules don't affect existing bookings.
- **Cron functions take `p_now`**, so tests can run them at a fixed time.
- **Account deletion** goes through the `delete-account` Edge Function. It needs a fresh email OTP (it checks the JWT `amr` claim) then notifies the other party of each future booking and removes it, and closes the user's conversations.

## Testing

| Level | How |
|---|---|
| ViewModel unit tests | `ProviderContainer` with overridden providers and fake repositories. No network. |
| Domain logic | Pure Dart tests (slot timeline, booking rules, calendar sync, time-off ranges, redirect rules) |
| Widget tests | `ProviderScope(overrides)` + `MaterialApp.router` with a test GoRouter. Widgets are found by `Key('feature.thing')`. |
| Database | pgTAP tests for every RPC, RLS policy, trigger and cron function (`supabase test db`) |
| CI | [`.github/workflows/app.yml`](.github/workflows/app.yml): `build_runner` → `dart format --set-exit-if-changed` → `flutter analyze` → `flutter test` |

The fake repository pattern ([`test/helpers/fake_time_off_repository.dart`](app/test/helpers/fake_time_off_repository.dart)):

```dart
class FakeTimeOffRepository implements TimeOffRepository {
  List<TimeOff> items;
  AppException? nextError;      // make the next call fail
  final calls = <String>[];     // record calls, e.g. 'delete:<id>'
  // ...in-memory implementation of every method
}
```

A typical ViewModel test:

```dart
final container = ProviderContainer(
  overrides: [
    timeOffRepositoryProvider.overrideWithValue(fakeTimeOff),
    shopRepositoryProvider.overrideWithValue(fakeShop),
    clockProvider.overrideWithValue(() => now), // Taipei 11/12 (Thu) 09:00
  ],
  retry: (_, _) => null,
);
container.listen(timeOffListViewModelProvider, (_, _) {}); // keep autoDispose alive
await container.read(timeOffListViewModelProvider.future);
```

## Running locally

Requirements: Flutter 3.47+, Docker, Supabase CLI.

```bash
# 1. Backend: local Supabase with all migrations and seed data
supabase start
supabase db reset
supabase test db                 # pgTAP tests

# 2. App
cd app
cp env/example.json env/local.json   # fill in the local Supabase URL / anon key
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter test
flutter run --flavor dev -t lib/main_dev.dart --dart-define-from-file=env/local.json
```

Push notifications and Crashlytics need your own Firebase project (`google-services.json` / `GoogleService-Info.plist` are not committed). Without them the app still runs, but without push. Test accounts are in [`supabase/seed.sql`](supabase/seed.sql).

## Documentation

All rules were specified before implementation. The documents are written in Traditional Chinese.

| Document | Content |
|---|---|
| [00 Handoff](docs/00-handoff.md) | Key decisions and why they were made, current progress |
| [01 Requirements](docs/01-requirements.md) | Features and business rules |
| [02 Architecture](docs/02-architecture.md) | Components, environments, deployment, packages |
| [03 Database](docs/03-database.md) | Tables, constraints, indexes, RLS |
| [04 Booking state machine](docs/04-booking-state-machine.md) | States, transitions, side effects |
| [05 Slot algorithm](docs/05-slot-algorithm.md) | Algorithm and edge cases |
| [06 Backend functions](docs/06-backend-functions.md) | RPCs, Edge Functions, cron, error codes |
| [07 Notifications & calendar](docs/07-notifications-calendar.md) | Push, notification center, calendar sync |
| [08 Chat & time off](docs/08-chat-and-time-off.md) | Chat and time-off flows |
| [09 Screens](docs/09-screens.md) | Every customer and shop screen, routes, deep links |
| [10 Dev tasks](docs/10-dev-tasks.md) | Milestones and task breakdown |
| [11 Open questions](docs/11-open-questions.md) | Decisions made during development |

AI development rules: [`CLAUDE.md`](CLAUDE.md) and [`.claude/skills/`](.claude/skills/) (`flutter-dev`, `supabase-dev`, `git-workflow`).

## Project status

The project was **stopped before store release and kept as a portfolio piece** (December 2026).

| Milestone | Status |
|---|---|
| M1–M4 Skeleton, database & auth, shop setup, slots & booking | Done |
| M5 Notifications & scheduling | Done (Android device verified) |
| M6 Calendar sync | Done (Android device verified) |
| M7 Chat & time off | Done (Android device verified) |
| M8.1–8.5 Website, share pages & deep links, account deletion, Crashlytics | Done |
| iOS | Universal Links configured; Apple Sign In, APNs and iOS flavors not done |
| M8.6–8.8 Store assets, production environment, TestFlight / Play testing | Not pursued |
| M9 Pilot with real shops | Not pursued |
