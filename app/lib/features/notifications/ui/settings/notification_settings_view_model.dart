import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../data/push_messaging.dart';
import '../../data/push_registration.dart';

part 'notification_settings_view_model.g.dart';

/// S11 通知設定（docs/09 §3.12）：只顯示這支手機的推播權限，不存偏好。
@riverpod
class NotificationSettingsViewModel extends _$NotificationSettingsViewModel {
  PushMessaging get _push => ref.read(pushMessagingProvider);

  @override
  Future<PushPermission> build() => _push.permissionStatus();

  /// 回到前景時重新讀取；變成已開啟時重新註冊推播 token
  Future<void> refresh() async {
    final before = state.value;
    final now = await _push.permissionStatus();
    if (!ref.mounted) return;
    state = AsyncData(now);
    if (now == PushPermission.granted && before != PushPermission.granted) {
      await ref.read(pushRegistrationProvider.notifier).refresh();
    }
  }

  /// 尚未設定 → 跳出系統詢問；已關閉 → 先試著詢問（Android 可能還能再問一次），
  /// 仍不允許就開啟系統設定頁
  Future<void> enable() async {
    final before = state.value;
    if (before == null || before == PushPermission.granted) return;
    final granted = await _push.requestPermission();
    if (!ref.mounted) return;
    if (granted) {
      state = const AsyncData(PushPermission.granted);
      await ref.read(pushRegistrationProvider.notifier).refresh();
      return;
    }
    state = const AsyncData(PushPermission.denied);
    // 剛在系統詢問中拒絕時不跳到設定頁；之前就已關閉才開啟設定頁
    if (before == PushPermission.denied) await _push.openSystemSettings();
  }
}
