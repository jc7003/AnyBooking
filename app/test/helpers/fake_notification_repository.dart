import 'dart:async';

import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/notifications/data/notification_repository.dart';
import 'package:anybooking/features/notifications/domain/app_notification.dart';

AppNotification testNotification(
  int id, {
  String title = '預約已確認',
  String body = '阿哲理髮 已確認 11/14（五）14:00 剪髮',
  String? route = '/bookings/b1',
  DateTime? readAt,
}) => AppNotification(
  id: id,
  type: 'booking_confirmed',
  title: title,
  body: body,
  data: {'route': ?route},
  readAt: readAt,
  createdAt: DateTime.utc(2026, 11, 12, 1, id),
);

/// 記憶體中的通知；依 id 由新到舊分頁
class FakeNotificationRepository implements NotificationRepository {
  FakeNotificationRepository([List<AppNotification>? items])
    : items = [...?items];

  List<AppNotification> items;
  final calls = <String>[];
  AppException? nextError;
  final changes = StreamController<void>.broadcast();

  @override
  Future<List<AppNotification>> fetchPage(
    String userId, {
    int? beforeId,
    int limit = 30,
  }) async {
    calls.add('fetchPage ${beforeId ?? '-'}');
    _throwIfNeeded();
    final sorted = [...items]..sort((a, b) => b.id.compareTo(a.id));
    return sorted
        .where((n) => beforeId == null || n.id < beforeId)
        .take(limit)
        .toList();
  }

  @override
  Future<int> unreadCount(String userId) async =>
      items.where((n) => n.isUnread).length;

  @override
  Future<void> markRead(List<int> ids) async {
    calls.add('markRead $ids');
    _throwIfNeeded();
    final now = DateTime.utc(2026, 11, 12, 9);
    items = [
      for (final n in items)
        n.isUnread && (ids.isEmpty || ids.contains(n.id))
            ? n.copyWith(readAt: now)
            : n,
    ];
  }

  @override
  Stream<void> watch(String userId) => changes.stream;

  void _throwIfNeeded() {
    final error = nextError;
    if (error != null) {
      nextError = null;
      throw error;
    }
  }
}
