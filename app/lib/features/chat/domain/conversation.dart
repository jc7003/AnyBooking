import 'package:freezed_annotation/freezed_annotation.dart';

import '../../booking/domain/booking.dart';

part 'conversation.freezed.dart';
part 'conversation.g.dart';

/// 對話串：一位客人 ↔ 一家店（conversations 表，docs/08 §1.1）
@freezed
abstract class Conversation with _$Conversation {
  const Conversation._();

  const factory Conversation({
    required String id,
    required String shopId,
    required String customerId,
    DateTime? lastMessageAt,
    String? lastMessagePreview,
    DateTime? customerLastReadAt,
    DateTime? merchantLastReadAt,

    /// 客人或店家擁有者刪除帳號的時間；設定後不能再傳訊息（docs/08 §1.6.1）
    DateTime? partyDeletedAt,

    /// 查詢時一併帶出的店家資料（店家未公開時客人讀不到，為 null）
    @JsonKey(name: 'shops') ConversationShop? shop,
  }) = _Conversation;

  factory Conversation.fromJson(Map<String, dynamic> json) =>
      _$ConversationFromJson(json);

  String get timezone => shop?.timezone ?? defaultShopTimezone;

  /// 對方已刪除帳號：顯示提示、停用輸入框
  bool get isPartyDeleted => partyDeletedAt != null;

  /// 未讀（docs/08 §1.4）：最後訊息晚於自己這一方的已讀時間
  bool isUnreadFor({required bool asMerchant}) {
    final last = lastMessageAt;
    if (last == null) return false;
    final read = asMerchant ? merchantLastReadAt : customerLastReadAt;
    return read == null || last.isAfter(read);
  }
}

@freezed
abstract class ConversationShop with _$ConversationShop {
  const factory ConversationShop({
    required String id,
    required String name,
    required String timezone,
  }) = _ConversationShop;

  factory ConversationShop.fromJson(Map<String, dynamic> json) =>
      _$ConversationShopFromJson(json);
}
