import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
import '../../../auth/data/auth_repository.dart';

part 'settings_view_model.g.dart';

/// S07 設定。目前只有登出；其他項目在 M2.12 之後加入。
/// 狀態：上一次操作的錯誤（null 表示沒有錯誤）。
@riverpod
class SettingsViewModel extends _$SettingsViewModel {
  @override
  AppErrorCode? build() => null;

  Future<void> signOut() async {
    state = null;
    try {
      await ref.read(authRepositoryProvider).signOut();
    } on AppException catch (e) {
      if (ref.mounted) state = e.code;
    }
  }
}
