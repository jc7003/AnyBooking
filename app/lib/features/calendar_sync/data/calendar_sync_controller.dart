import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/time/clock.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/data/auth_repository.dart';
import '../../booking/data/booking_realtime.dart';
import '../../booking/data/booking_repository.dart';
import '../../booking/domain/booking.dart';
import '../../shop/data/shop_repository.dart';
import '../domain/booking_calendar_event.dart';
import '../domain/calendar_event_data.dart';
import '../domain/calendar_gateway.dart';
import '../domain/calendar_sync_entry.dart';
import '../domain/calendar_sync_service.dart';
import 'calendar_preferences.dart';
import 'plugin_calendar_gateway.dart';

part 'calendar_sync_controller.g.dart';

@Riverpod(keepAlive: true)
CalendarGateway calendarGateway(Ref ref) => PluginCalendarGateway();

@Riverpod(keepAlive: true)
CalendarPreferences calendarPreferences(Ref ref) =>
    SharedPrefsCalendarPreferences();

/// 對照表（預約詳情判斷是否已加入行事曆）；同步或手動加入後重新讀取
@riverpod
Future<Map<String, CalendarSyncEntry>> calendarSyncEntries(Ref ref) =>
    ref.read(calendarPreferencesProvider).entries();

enum CalendarEnableResult { enabled, permissionDenied }

/// 行事曆同步的觸發與執行（docs/07 §3.2）：
/// 登入後、預約有變化（Realtime）時同步；回到前景由 [CalendarSyncHost] 呼叫 [sync]。
/// 同步失敗不影響 App 其他功能，只記錄 log。
@Riverpod(keepAlive: true)
class CalendarSyncController extends _$CalendarSyncController {
  Future<void>? _running;
  var _again = false;

  // 以手機語系產生事件文字（App 介面固定為繁體中文）
  final _l10n = lookupAppLocalizations(const Locale('zh'));

  @override
  void build() {
    ref.listen(authUserProvider, (previous, next) {
      final user = next.value;
      if (user == null || previous?.value?.id == user.id) return;
      // 換帳號：客人預約的 Realtime 依使用者重新訂閱
      // （店家的會隨 myShopProvider 自動重建，不需要 invalidate）
      ref.invalidate(myBookingChangesProvider);
      unawaited(sync());
    }, fireImmediately: true);
    ref.listen(myBookingChangesProvider, (_, next) {
      if (next.hasValue) unawaited(sync());
    });
    ref.listen(shopBookingChangesProvider, (_, next) {
      if (next.hasValue) unawaited(sync());
    });
  }

  CalendarPreferences get _prefs => ref.read(calendarPreferencesProvider);
  CalendarSyncService get _service =>
      CalendarSyncService(ref.read(calendarGatewayProvider));

  /// 同時只跑一次；執行中又被觸發時，結束後再跑一次
  Future<void> sync() {
    if (_running != null) {
      _again = true;
      return _running!;
    }
    return _running = _syncLoop().whenComplete(() => _running = null);
  }

  Future<void> _syncLoop() async {
    do {
      _again = false;
      try {
        await _syncOnce();
      } catch (e) {
        debugPrint('calendar sync failed: $e');
      }
    } while (_again && ref.mounted);
  }

  Future<void> _syncOnce() async {
    final userId = ref.read(authRepositoryProvider).currentUser?.id;
    if (userId == null) return;
    final now = ref.read(clockProvider)();
    // 任何一個查詢失敗就整個放棄（拋出），避免誤刪行事曆事件
    final targets = await _targets(userId, now);
    final updated = await _service.sync(
      targets: targets,
      entries: await _prefs.entries(),
      autoSync: await _prefs.autoSync() ?? false,
      calendarId: await _prefs.calendarId(),
      now: now,
    );
    await _prefs.saveEntries(updated);
    if (ref.mounted) ref.invalidate(calendarSyncEntriesProvider);
  }

  Future<List<CalendarSyncTarget>> _targets(String userId, DateTime now) async {
    final bookings = ref.read(bookingRepositoryProvider);
    bool upcoming(Booking b) =>
        b.status == BookingStatus.confirmed && b.endsAt.isAfter(now);

    final mine = (await bookings.fetchMine(userId)).where(upcoming);
    final shop = await ref.read(myShopProvider.future);
    final forShop = shop == null
        ? const <Booking>[]
        : (await bookings.fetchForShop(
            shop.id,
            statuses: const [BookingStatus.confirmed],
            from: now.subtract(const Duration(days: 1)),
          )).where(upcoming).toList();
    final names = await bookings.fetchCustomerNames(
      forShop.map((b) => b.customerId),
    );
    return [
      for (final b in mine)
        CalendarSyncTarget(
          bookingId: b.id,
          event: customerCalendarEvent(b, _l10n),
        ),
      for (final b in forShop)
        CalendarSyncTarget(
          bookingId: b.id,
          event: merchantCalendarEvent(b, names[b.customerId], _l10n),
        ),
    ];
  }

  /// 首次詢問選「自動加入」或設定頁打開開關：要求權限，允許後開始同步
  Future<CalendarEnableResult> enableAutoSync() async {
    final calendar = ref.read(calendarGatewayProvider);
    final granted =
        await calendar.permission() == CalendarPermission.granted ||
        await calendar.requestPermission() == CalendarPermission.granted;
    await _prefs.setAutoSync(granted);
    if (!granted) return CalendarEnableResult.permissionDenied;
    unawaited(sync());
    return CalendarEnableResult.enabled;
  }

  /// 首次詢問選「不用了」或設定頁關閉開關
  Future<void> disableAutoSync() => _prefs.setAutoSync(false);

  /// 預約詳情的「加入行事曆」（客人）。回傳是否加入成功（沒有權限時為 false）
  Future<bool> addManually(Booking booking) async {
    final entry = await _service.addManually(
      CalendarSyncTarget(
        bookingId: booking.id,
        event: customerCalendarEvent(booking, _l10n),
      ),
      calendarId: await _prefs.calendarId(),
      now: ref.read(clockProvider)(),
    );
    if (entry == null) return false;
    await _prefs.saveEntries({...await _prefs.entries(), booking.id: entry});
    if (ref.mounted) ref.invalidate(calendarSyncEntriesProvider);
    return true;
  }
}
