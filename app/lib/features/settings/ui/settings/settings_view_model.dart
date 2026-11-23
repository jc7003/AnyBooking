import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
import '../../../../core/launch/external_links.dart';
import '../../../../core/telemetry/telemetry.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../mode/data/app_mode_repository.dart';
import '../../../notifications/data/push_registration.dart';
import '../../../shop/data/shop_repository.dart';

part 'settings_view_model.g.dart';

/// 「切換為店家」的結果；View 依結果導向
enum MerchantSwitchResult {
  /// 已切換為店家模式 → /merchant/today
  switched,

  /// 還沒有店家 → M01 建立店家
  needsSetup,

  /// 失敗（錯誤顯示在畫面上）
  failed,
}

/// S07 設定。狀態：上一次操作的錯誤（null 表示沒有錯誤）。
@riverpod
class SettingsViewModel extends _$SettingsViewModel {
  @override
  AppErrorCode? build() => null;

  /// 以瀏覽器開啟網站上的隱私權政策、服務條款（docs/09 §4）
  Future<void> openPrivacyPolicy() =>
      ref.read(externalLinksProvider).openWebPage(WebsiteLinks.privacy);

  Future<void> openTerms() =>
      ref.read(externalLinksProvider).openWebPage(WebsiteLinks.terms);

  /// 非 prod 的「傳送測試當機」（docs/02 §9）：App 會立即關閉
  void sendTestCrash() => ref.read(telemetryProvider).testCrash();

  Future<void> signOut() async {
    state = null;
    try {
      // 登出前移除推播 token（RPC 需要登入狀態）
      await ref.read(pushRegistrationProvider.notifier).unregister();
      await ref.read(authRepositoryProvider).signOut();
    } on AppException catch (e) {
      if (ref.mounted) state = e.code;
    }
  }

  /// docs/09 §3.4：沒有店家時進入 M01；有店家時切換為店家模式
  Future<MerchantSwitchResult> switchToMerchant() async {
    state = null;
    try {
      // 重新查詢，避免使用過期的快取（例如剛在別的裝置建立店家）
      ref.invalidate(myShopProvider);
      final shop = await ref.read(myShopProvider.future);
      if (shop == null) return MerchantSwitchResult.needsSetup;
      await ref.read(currentAppModeProvider.notifier).setMode(AppMode.merchant);
      return MerchantSwitchResult.switched;
    } on AppException catch (e) {
      if (ref.mounted) state = e.code;
      return MerchantSwitchResult.failed;
    }
  }

  Future<void> switchToCustomer() async {
    state = null;
    await ref.read(currentAppModeProvider.notifier).setMode(AppMode.customer);
  }
}
