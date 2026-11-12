import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'clock.g.dart';

/// 目前時間。測試時覆寫成固定時間。
@Riverpod(keepAlive: true)
DateTime Function() clock(Ref ref) => DateTime.now;
