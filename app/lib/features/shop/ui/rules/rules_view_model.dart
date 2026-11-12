import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
import '../../data/shop_repository.dart';
import '../../data/shop_settings_repository.dart';
import '../../domain/shop_settings.dart';

part 'rules_view_model.freezed.dart';
part 'rules_view_model.g.dart';

@freezed
abstract class RulesState with _$RulesState {
  const factory RulesState({
    required ShopSettings settings,
    @Default(false) bool isSaving,
    AppErrorCode? error,
  }) = _RulesState;
}

/// M08 預約規則。每個子設定按「儲存」就立即寫入。
@riverpod
class RulesViewModel extends _$RulesViewModel {
  @override
  Future<RulesState> build() async {
    final shop = await fetchMyShopOrThrow(ref);
    final settings = await ref
        .read(shopSettingsRepositoryProvider)
        .fetch(shop.id);
    return RulesState(settings: settings);
  }

  /// 成功回傳 true（View 關閉子設定）
  Future<bool> saveSettings(ShopSettings next) async {
    final current = state.value;
    if (current == null || current.isSaving) return false;
    if (next == current.settings) return true;
    state = AsyncData(current.copyWith(isSaving: true, error: null));
    try {
      final saved = await ref.read(shopSettingsRepositoryProvider).update(next);
      if (!ref.mounted) return false;
      state = AsyncData(current.copyWith(settings: saved, isSaving: false));
      return true;
    } on AppException catch (e) {
      if (ref.mounted) {
        state = AsyncData(current.copyWith(isSaving: false, error: e.code));
      }
      return false;
    }
  }
}
