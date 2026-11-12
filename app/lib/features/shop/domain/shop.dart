import 'package:freezed_annotation/freezed_annotation.dart';

part 'shop.freezed.dart';
part 'shop.g.dart';

/// 店家（shops 表，docs/03 §2）。MVP：一人一店。
@freezed
abstract class Shop with _$Shop {
  const factory Shop({
    required String id,
    required String ownerId,
    required String name,
    String? description,
    String? address,
    String? phone,
    String? coverPath,
    required String shareCode,
    required String timezone,
    required bool isPublished,
  }) = _Shop;

  factory Shop.fromJson(Map<String, dynamic> json) => _$ShopFromJson(json);
}

/// 公開前的檢查項目（docs/09 §3.3）
@freezed
abstract class ShopSetupProgress with _$ShopSetupProgress {
  const ShopSetupProgress._();

  const factory ShopSetupProgress({
    required int activeServiceCount,
    required int businessHourCount,
  }) = _ShopSetupProgress;

  bool get hasActiveService => activeServiceCount > 0;
  bool get hasBusinessHours => businessHourCount > 0;

  /// 至少 1 個上架中的服務，且至少 1 個營業時段
  bool get canPublish => hasActiveService && hasBusinessHours;
}
