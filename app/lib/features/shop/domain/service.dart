import 'package:freezed_annotation/freezed_annotation.dart';

part 'service.freezed.dart';
part 'service.g.dart';

/// 服務項目（services 表，docs/03 §3、docs/01 §2.1）
@freezed
abstract class Service with _$Service {
  const factory Service({
    required String id,
    required String shopId,
    required String name,
    String? description,
    required int durationMinutes,

    /// 新台幣；null = 不顯示價格
    int? price,
    required bool isActive,
    required int sortOrder,
  }) = _Service;

  factory Service.fromJson(Map<String, dynamic> json) =>
      _$ServiceFromJson(json);
}

/// 時長選項：30 分鐘的倍數，上限 480（docs/01 §2.1）
final serviceDurationOptions = List<int>.unmodifiable([
  for (var minutes = 30; minutes <= 480; minutes += 30) minutes,
]);

/// 服務編輯表單的輸入（尚未驗證）
@freezed
abstract class ServiceDraft with _$ServiceDraft {
  const ServiceDraft._();

  const factory ServiceDraft({
    /// null = 新增
    String? id,
    @Default('') String name,
    @Default('') String description,
    @Default(60) int durationMinutes,

    /// 使用者輸入的文字；空白 = 不顯示價格
    @Default('') String priceText,
    @Default(true) bool isActive,
  }) = _ServiceDraft;

  factory ServiceDraft.fromService(Service service) => ServiceDraft(
    id: service.id,
    name: service.name,
    description: service.description ?? '',
    durationMinutes: service.durationMinutes,
    priceText: service.price?.toString() ?? '',
    isActive: service.isActive,
  );

  bool get nameMissing => name.trim().isEmpty;

  /// 價格：空白或 0 以上的整數
  bool get priceInvalid {
    final text = priceText.trim();
    if (text.isEmpty) return false;
    final value = int.tryParse(text);
    return value == null || value < 0;
  }

  bool get durationInvalid => !serviceDurationOptions.contains(durationMinutes);

  bool get isValid => !nameMissing && !priceInvalid && !durationInvalid;

  int? get price {
    final text = priceText.trim();
    return text.isEmpty ? null : int.tryParse(text);
  }

  String? get trimmedDescription {
    final text = description.trim();
    return text.isEmpty ? null : text;
  }
}
