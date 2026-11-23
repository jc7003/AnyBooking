import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/telemetry/telemetry.dart';
import '../features/auth/data/auth_repository.dart';

part 'telemetry_user_sync.g.dart';

/// 登入狀態改變時更新當機回報與事件分析的使用者 ID（docs/02 §9）：
/// 只送 Supabase 使用者 UUID，登出時清除
@Riverpod(keepAlive: true)
void telemetryUserSync(Ref ref) {
  ref.listen(authUserProvider, (previous, next) {
    if (!next.hasValue) return;
    final id = next.value?.id;
    if (previous != null && previous.hasValue && previous.value?.id == id) {
      return;
    }
    ref.read(telemetryProvider).setUserId(id);
  }, fireImmediately: true);
}
