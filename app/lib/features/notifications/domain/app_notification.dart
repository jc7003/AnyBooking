import 'package:freezed_annotation/freezed_annotation.dart';

part 'app_notification.freezed.dart';
part 'app_notification.g.dart';

/// App 內通知（notifications 表，docs/03 §6、docs/07 §1）
@freezed
abstract class AppNotification with _$AppNotification {
  const AppNotification._();

  const factory AppNotification({
    required int id,
    required String type,
    required String title,
    required String body,
    @Default(<String, dynamic>{}) Map<String, dynamic> data,
    DateTime? readAt,
    required DateTime createdAt,
  }) = _AppNotification;

  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      _$AppNotificationFromJson(json);

  bool get isUnread => readAt == null;

  /// 點擊後前往的路由（data.route）
  String? get route => data['route'] as String?;
}
