import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../auth/data/auth_repository.dart';
import '../../shop/data/shop_repository.dart';

part 'app_mode_repository.g.dart';

/// 客人模式／店家模式（docs/09 §3.4）
enum AppMode { customer, merchant }

/// 目前模式存在手機本地。記錄是哪個帳號的設定，換帳號登入時不會沿用。
abstract interface class AppModeRepository {
  Future<AppMode?> read(String userId);

  Future<void> write(String userId, AppMode mode);
}

class SharedPrefsAppModeRepository implements AppModeRepository {
  SharedPrefsAppModeRepository([SharedPreferencesAsync? prefs])
    : _prefs = prefs ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _prefs;

  static const _userKey = 'app_mode.user_id';
  static const _modeKey = 'app_mode.mode';

  @override
  Future<AppMode?> read(String userId) async {
    if (await _prefs.getString(_userKey) != userId) return null;
    final name = await _prefs.getString(_modeKey);
    return AppMode.values.where((m) => m.name == name).firstOrNull;
  }

  @override
  Future<void> write(String userId, AppMode mode) async {
    await _prefs.setString(_userKey, userId);
    await _prefs.setString(_modeKey, mode.name);
  }
}

@Riverpod(keepAlive: true)
AppModeRepository appModeRepository(Ref ref) => SharedPrefsAppModeRepository();

/// 目前模式。沒有登入、沒有店家，或讀取失敗時一律為客人模式。
@Riverpod(keepAlive: true)
class CurrentAppMode extends _$CurrentAppMode {
  @override
  Future<AppMode> build() async {
    final user = await ref.watch(authUserProvider.future);
    if (user == null) return AppMode.customer;
    final shop = await ref.watch(myShopProvider.future);
    if (shop == null) return AppMode.customer;
    return await ref.read(appModeRepositoryProvider).read(user.id) ??
        AppMode.customer;
  }

  /// 切換模式。切換到店家模式前，呼叫端要確認已有店家。
  Future<void> setMode(AppMode mode) async {
    final userId = ref.read(authRepositoryProvider).currentUser?.id;
    if (userId == null) return;
    // 先寫入再更新狀態：之後若因店家資料更新而重新 build，讀到的是新值
    await ref.read(appModeRepositoryProvider).write(userId, mode);
    if (ref.mounted) state = AsyncData(mode);
  }
}
