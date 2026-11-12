import 'package:freezed_annotation/freezed_annotation.dart';

part 'shop_settings.freezed.dart';
part 'shop_settings.g.dart';

/// 最晚下單時間的模式（lead_time_mode）
enum LeadTimeMode {
  /// 開始前 N 分鐘
  @JsonValue('minutes_before')
  minutesBefore,

  /// 前一天 HH:mm 前
  @JsonValue('previous_day_at')
  previousDayAt,
}

/// 預約規則（shop_settings 表，docs/01 §2.3、docs/03 §2）
@freezed
abstract class ShopSettings with _$ShopSettings {
  const factory ShopSettings({
    required String shopId,
    required int bookingWindowMonths,
    required int bufferMinutes,
    required LeadTimeMode leadTimeMode,
    required int leadTimeMinutes,

    /// 資料庫的 time（"21:00:00"）
    required String leadTimePrevDayAt,
    required int confirmTimeoutHours,

    /// null = 不限制
    int? dailyLimitPerCustomer,
  }) = _ShopSettings;

  factory ShopSettings.fromJson(Map<String, dynamic> json) =>
      _$ShopSettingsFromJson(json);
}

/// 各設定的選項，與資料庫 check constraint 一致（docs/01 §2.3）
abstract final class RuleOptions {
  static const bookingWindowMonths = [1, 2, 3, 4, 5, 6];
  static const bufferMinutes = [0, 5, 10, 15, 20, 30];

  /// 0 = 不限制
  static const leadTimeMinutes = [0, 30, 60, 120, 180, 360, 720, 1440];
  static const confirmTimeoutHours = [1, 3, 6, 12, 24, 48];
  static const dailyLimitMin = 1;
  static const dailyLimitMax = 10;
}
