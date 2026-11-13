import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/calendar_sync_controller.dart';

/// 讓行事曆同步在整個 App 運作：啟動時建立 [CalendarSyncController]
/// （登入後與預約變化時同步），回到前景時再同步一次（docs/07 §3.2）
class CalendarSyncHost extends ConsumerStatefulWidget {
  const CalendarSyncHost({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<CalendarSyncHost> createState() => _CalendarSyncHostState();
}

class _CalendarSyncHostState extends ConsumerState<CalendarSyncHost> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () =>
          unawaited(ref.read(calendarSyncControllerProvider.notifier).sync()),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(calendarSyncControllerProvider);
    return widget.child;
  }
}
