import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
import '../../../../core/telemetry/telemetry.dart';
import '../../../auth/data/auth_repository.dart';
import '../../data/shop_repository.dart';
import '../../domain/shop.dart';

part 'merchant_setup_view_model.freezed.dart';
part 'merchant_setup_view_model.g.dart';

/// M01 的步驟（docs/09 §3.3）
enum SetupStep { name, services, hours, rules, publish }

@freezed
abstract class MerchantSetupState with _$MerchantSetupState {
  const factory MerchantSetupState({
    required SetupStep step,
    Shop? shop,
    ShopSetupProgress? progress,
    @Default(false) bool isSubmitting,
    @Default(false) bool nameMissing,
    AppErrorCode? error,

    /// 流程結束（已公開或選擇稍後再公開）；View 收到後導向下一頁
    @Default(false) bool completed,
  }) = _MerchantSetupState;
}

/// M01 建立店家。
///
/// 資料流：進入時向 Repository 查詢自己的店家；已有店家就從「服務」繼續，
/// 已公開則直接結束。建立店家或公開後 invalidate [myShopProvider]，
/// 讓其他畫面（設定頁、路由）拿到最新資料。
@riverpod
class MerchantSetupViewModel extends _$MerchantSetupViewModel {
  @override
  Future<MerchantSetupState> build() async {
    // 直接查詢最新資料（不依賴 myShopProvider 的快取）
    final userId = ref.read(authRepositoryProvider).currentUser?.id;
    if (userId == null) throw const AppException(AppErrorCode.notAuthenticated);
    final shop = await ref.read(shopRepositoryProvider).fetchMine(userId);
    if (shop == null) return const MerchantSetupState(step: SetupStep.name);
    return MerchantSetupState(
      step: SetupStep.services,
      shop: shop,
      completed: shop.isPublished,
    );
  }

  MerchantSetupState? get _current => state.value;

  void _emit(MerchantSetupState next) {
    if (ref.mounted) state = AsyncData(next);
  }

  /// ① 店名：建立店家
  Future<void> submitName(String name) async {
    final current = _current;
    if (current == null || current.isSubmitting) return;
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      _emit(current.copyWith(nameMissing: true, error: null));
      return;
    }
    final userId = ref.read(authRepositoryProvider).currentUser?.id;
    if (userId == null) {
      _emit(current.copyWith(error: AppErrorCode.notAuthenticated));
      return;
    }

    _emit(
      current.copyWith(isSubmitting: true, nameMissing: false, error: null),
    );
    try {
      final shop = await ref
          .read(shopRepositoryProvider)
          .create(userId, name: trimmed);
      if (!ref.mounted) return;
      ref.invalidate(myShopProvider);
      _emit(
        current.copyWith(
          shop: shop,
          step: SetupStep.services,
          isSubmitting: false,
          nameMissing: false,
        ),
      );
    } on AppException catch (e) {
      _emit(current.copyWith(isSubmitting: false, error: e.code));
    }
  }

  /// 前往下一步；進入「公開」時讀取檢查項目
  Future<void> next() async {
    final current = _current;
    if (current == null || current.step == SetupStep.publish) return;
    final step = SetupStep.values[current.step.index + 1];
    _emit(current.copyWith(step: step, error: null));
    if (step == SetupStep.publish) await refreshProgress();
  }

  /// 回到上一步。店家建立後不能回到「店名」（改名在 M05）。
  void back() {
    final current = _current;
    if (current == null || current.step.index <= SetupStep.services.index) {
      return;
    }
    _emit(
      current.copyWith(
        step: SetupStep.values[current.step.index - 1],
        error: null,
      ),
    );
  }

  Future<void> refreshProgress() async {
    final current = _current;
    final shop = current?.shop;
    if (current == null || shop == null) return;
    _emit(current.copyWith(isSubmitting: true, error: null));
    try {
      final progress = await ref
          .read(shopRepositoryProvider)
          .fetchSetupProgress(shop.id);
      _emit(current.copyWith(progress: progress, isSubmitting: false));
    } on AppException catch (e) {
      _emit(current.copyWith(isSubmitting: false, error: e.code));
    }
  }

  /// ⑤ 公開：至少 1 個上架中的服務 + 1 個營業時段
  Future<void> publish() async {
    final current = _current;
    final shop = current?.shop;
    if (current == null || shop == null || current.isSubmitting) return;
    if (current.progress?.canPublish != true) return;

    _emit(current.copyWith(isSubmitting: true, error: null));
    try {
      final updated = await ref
          .read(shopRepositoryProvider)
          .setPublished(shop.id, published: true);
      ref.read(telemetryProvider).logEvent(AnalyticsEvent.shopPublished);
      if (!ref.mounted) return;
      ref.invalidate(myShopProvider);
      _emit(
        current.copyWith(shop: updated, isSubmitting: false, completed: true),
      );
    } on AppException catch (e) {
      _emit(current.copyWith(isSubmitting: false, error: e.code));
    }
  }

  /// 稍後再公開（之後在 M05 切換）
  void publishLater() {
    final current = _current;
    if (current == null || current.shop == null) return;
    _emit(current.copyWith(completed: true));
  }
}
