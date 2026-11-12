import 'package:anybooking/features/mode/data/app_mode_repository.dart';

/// 測試用：在記憶體中保存模式（不使用 shared_preferences）。
class FakeAppModeRepository implements AppModeRepository {
  final stored = <String, AppMode>{};

  @override
  Future<AppMode?> read(String userId) async => stored[userId];

  @override
  Future<void> write(String userId, AppMode mode) async =>
      stored[userId] = mode;
}
