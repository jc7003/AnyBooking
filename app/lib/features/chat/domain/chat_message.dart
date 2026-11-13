import 'package:freezed_annotation/freezed_annotation.dart';

part 'chat_message.freezed.dart';
part 'chat_message.g.dart';

enum MessageKind { text, system }

/// 對話中的一則訊息（messages 表，docs/08 §1.2）
@freezed
abstract class ChatMessage with _$ChatMessage {
  const ChatMessage._();

  const factory ChatMessage({
    required int id,
    required String conversationId,

    /// 系統訊息為 null
    String? senderId,
    required MessageKind kind,
    required String body,

    /// 系統訊息連結到的預約
    String? bookingId,
    required DateTime createdAt,
  }) = _ChatMessage;

  factory ChatMessage.fromJson(Map<String, dynamic> json) =>
      _$ChatMessageFromJson(json);

  bool get isSystem => kind == MessageKind.system;
}
