# 新功能骨架（flutter-dev）

以一個假想的「筆記」功能 `sample_note` 示範完整的一組檔案。這些程式曾放進專案實際跑過 `build_runner`、`flutter analyze`、`flutter test`，全部通過。

使用方式：把 `SampleNote`／`sampleNote`／`sample_note`／`sample_notes` 換成新功能的名稱，`docs/xx §x`、`Mxx` 換成實際的規格章節與畫面編號，刪掉用不到的方法。

注意：
- View 的標題借用了 `l10n.timeOffTitle`，實際使用時要在 `app_zh.arb` 新增自己的 key
- `reasonRequired` 只是示範「輸入不合法」時用的錯誤碼，請改成 `docs/06 §1` 中適合的錯誤碼

## Model：`lib/features/<name>/domain/<name>.dart`

```dart
import 'package:freezed_annotation/freezed_annotation.dart';

part 'sample_note.freezed.dart';
part 'sample_note.g.dart';

/// 筆記（sample_notes 表，docs/03 §x）
@freezed
abstract class SampleNote with _$SampleNote {
  const factory SampleNote({
    required String id,
    required String shopId,
    required DateTime createdAt,
    @Default('') String body,
  }) = _SampleNote;

  factory SampleNote.fromJson(Map<String, dynamic> json) =>
      _$SampleNoteFromJson(json);
}
```

## Repository + provider：`lib/features/<name>/data/<name>_repository.dart`

```dart
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/error/app_exception.dart';
import '../../../core/supabase/supabase_client_provider.dart';
import '../domain/sample_note.dart';

part 'sample_note_repository.g.dart';

/// 筆記（docs/06 §x）。讀取與刪除直接查表（RLS）；新增經由 RPC。
abstract interface class SampleNoteRepository {
  Future<List<SampleNote>> fetchAll(String shopId);

  Future<void> delete(String noteId);

  /// 回傳新筆記的 id
  Future<String> create(String body, {required DateTime at});
}

class SupabaseSampleNoteRepository implements SampleNoteRepository {
  SupabaseSampleNoteRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<SampleNote>> fetchAll(String shopId) => _guard(() async {
    final rows = await _client
        .from('sample_notes')
        .select('id, shop_id, created_at, body')
        .eq('shop_id', shopId)
        .order('created_at', ascending: false);
    return rows.map(SampleNote.fromJson).toList();
  });

  @override
  Future<void> delete(String noteId) =>
      _guard(() => _client.from('sample_notes').delete().eq('id', noteId));

  @override
  Future<String> create(String body, {required DateTime at}) =>
      _guard(() async {
        final id = await _client.rpc<String>(
          'create_sample_note',
          params: {'p_body': body, 'p_at': at.toUtc().toIso8601String()},
        );
        return id;
      });

  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } catch (e) {
      throw AppException.from(e);
    }
  }
}

@Riverpod(keepAlive: true)
SampleNoteRepository sampleNoteRepository(Ref ref) =>
    SupabaseSampleNoteRepository(ref.watch(supabaseClientProvider));
```

## ViewModel + State：`lib/features/<name>/ui/list/<name>_list_view_model.dart`

```dart
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
import '../../../../core/time/clock.dart';
import '../../../shop/data/shop_repository.dart';
import '../../data/sample_note_repository.dart';
import '../../domain/sample_note.dart';

part 'sample_note_list_view_model.freezed.dart';
part 'sample_note_list_view_model.g.dart';

@freezed
abstract class SampleNoteListState with _$SampleNoteListState {
  const factory SampleNoteListState({
    required String timezone,
    required List<SampleNote> items,
    AppErrorCode? error,
  }) = _SampleNoteListState;
}

/// Mxx 筆記列表（/merchant/notes，docs/09 §x）
@riverpod
class SampleNoteListViewModel extends _$SampleNoteListViewModel {
  @override
  Future<SampleNoteListState> build() async {
    final shop = await fetchMyShopOrThrow(ref);
    final items = await ref
        .read(sampleNoteRepositoryProvider)
        .fetchAll(shop.id);
    return SampleNoteListState(timezone: shop.timezone, items: items);
  }

  /// 成功回傳 true；失敗時錯誤放在 state.error
  Future<bool> add(String body) async {
    final current = state.value;
    if (current == null) return false;
    final text = body.trim();
    if (text.isEmpty) {
      state = AsyncData(current.copyWith(error: AppErrorCode.reasonRequired));
      return false;
    }
    try {
      await ref
          .read(sampleNoteRepositoryProvider)
          .create(text, at: ref.read(clockProvider)());
      if (!ref.mounted) return false;
      // 重新載入並等待完成：回傳後 state 已是最新資料，接著的操作不會用到舊資料
      ref.invalidateSelf();
      await future;
      return true;
    } on AppException catch (e) {
      if (ref.mounted) state = AsyncData(current.copyWith(error: e.code));
      return false;
    }
  }

  Future<void> delete(String noteId) async {
    final current = state.value;
    if (current == null) return;
    try {
      await ref.read(sampleNoteRepositoryProvider).delete(noteId);
      if (!ref.mounted) return;
      state = AsyncData(
        current.copyWith(
          items: [
            for (final n in current.items)
              if (n.id != noteId) n,
          ],
          error: null,
        ),
      );
    } on AppException catch (e) {
      if (ref.mounted) state = AsyncData(current.copyWith(error: e.code));
    }
  }
}
```

## View：`lib/features/<name>/ui/list/<name>_list_view.dart`

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/error_messages.dart';
import '../../../../core/format/date_text.dart';
import '../../../../core/time/shop_time.dart';
import '../../../../core/widgets/async_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import 'sample_note_list_view_model.dart';

/// Mxx 筆記列表（/merchant/notes）
class SampleNoteListView extends ConsumerWidget {
  const SampleNoteListView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(sampleNoteListViewModelProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.timeOffTitle)),
      body: switch (async) {
        AsyncData(:final value) => RefreshIndicator(
          onRefresh: () => ref.refresh(sampleNoteListViewModelProvider.future),
          child: ListView(
            children: [
              if (value.error case final error?)
                ListTile(
                  title: Text(
                    error.message(l10n),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              for (final n in value.items)
                ListTile(
                  key: Key('sampleNote.${n.id}'),
                  title: Text(n.body),
                  subtitle: Text(
                    dateTimeText(inShopTime(n.createdAt, value.timezone), l10n),
                  ),
                  trailing: IconButton(
                    key: Key('sampleNote.${n.id}.delete'),
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => ref
                        .read(sampleNoteListViewModelProvider.notifier)
                        .delete(n.id),
                  ),
                ),
            ],
          ),
        ),
        AsyncError(:final error) => LoadErrorView(
          error: error,
          onRetry: () => ref.invalidate(sampleNoteListViewModelProvider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}
```

## 假 Repository：`test/helpers/fake_<name>_repository.dart`

```dart
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/sample_note/data/sample_note_repository.dart';
import 'package:anybooking/features/sample_note/domain/sample_note.dart';

/// 測試用：在記憶體中保存筆記
class FakeSampleNoteRepository implements SampleNoteRepository {
  FakeSampleNoteRepository({List<SampleNote>? items}) : items = [...?items];

  List<SampleNote> items;

  /// 設定後，下一次呼叫丟出這個錯誤
  AppException? nextError;
  final calls = <String>[];

  void _throwIfNeeded() {
    final error = nextError;
    if (error != null) {
      nextError = null;
      throw error;
    }
  }

  @override
  Future<List<SampleNote>> fetchAll(String shopId) async {
    _throwIfNeeded();
    return [...items];
  }

  @override
  Future<void> delete(String noteId) async {
    calls.add('delete:$noteId');
    _throwIfNeeded();
    items.removeWhere((n) => n.id == noteId);
  }

  @override
  Future<String> create(String body, {required DateTime at}) async {
    calls.add('create:$body');
    _throwIfNeeded();
    final note = SampleNote(
      id: 'n${items.length + 1}',
      shopId: 'shop-1',
      createdAt: at,
      body: body,
    );
    items.insert(0, note);
    return note.id;
  }
}
```

## ViewModel 測試：`test/features/<name>/<name>_list_view_model_test.dart`

```dart
import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/core/telemetry/telemetry.dart';
import 'package:anybooking/core/time/clock.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/domain/auth_user.dart';
import 'package:anybooking/features/sample_note/data/sample_note_repository.dart';
import 'package:anybooking/features/sample_note/ui/list/sample_note_list_view_model.dart';
import 'package:anybooking/features/shop/data/shop_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_sample_note_repository.dart';
import '../../helpers/fake_shop_repository.dart';
import '../../helpers/fake_telemetry.dart';

/// 台北 11/12（四）09:00
final now = DateTime.utc(2026, 11, 12, 1);

void main() {
  late FakeSampleNoteRepository repository;
  late ProviderContainer container;

  setUp(() {
    repository = FakeSampleNoteRepository();
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(signedInAs: const AuthUser(id: 'u1')),
        ),
        shopRepositoryProvider.overrideWithValue(
          FakeShopRepository(shop: testShop(published: true)),
        ),
        sampleNoteRepositoryProvider.overrideWithValue(repository),
        clockProvider.overrideWithValue(() => now),
        telemetryProvider.overrideWithValue(FakeTelemetry()),
      ],
      retry: (_, _) => null,
    );
    // 讓 autoDispose 的 provider 在測試期間保持存活
    container.listen(sampleNoteListViewModelProvider, (_, _) {});
  });
  tearDown(() => container.dispose());

  SampleNoteListViewModel vm() =>
      container.read(sampleNoteListViewModelProvider.notifier);
  Future<SampleNoteListState> state() =>
      container.read(sampleNoteListViewModelProvider.future);

  test('adds a trimmed note and reloads', () async {
    await state();
    expect(await vm().add('  剪短一點 '), isTrue);
    expect(repository.calls.single, 'create:剪短一點');
    expect((await state()).items.single.body, '剪短一點');
  });

  test('an empty note is not sent', () async {
    await state();
    expect(await vm().add('  '), isFalse);
    expect(repository.calls, isEmpty);
    expect((await state()).error, AppErrorCode.reasonRequired);
  });

  test('a failed delete keeps the list and shows the error', () async {
    // setUp 時 ViewModel 已載入完成，之後才改 repository.items 不會反映，
    // 所以用操作建立資料（或在建立 container 之前就放好資料）
    await state();
    await vm().add('a');
    repository.nextError = const AppException(AppErrorCode.notAllowed);
    await vm().delete('n1');
    final s = await state();
    expect(s.items, hasLength(1));
    expect(s.error, AppErrorCode.notAllowed);
  });
}
```
