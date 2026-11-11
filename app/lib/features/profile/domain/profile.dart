import 'package:freezed_annotation/freezed_annotation.dart';

part 'profile.freezed.dart';
part 'profile.g.dart';

/// 自己的個人資料（profiles 表，docs/03 §2）
@freezed
abstract class Profile with _$Profile {
  const Profile._();

  const factory Profile({
    required String id,
    required String displayName,
    String? avatarPath,
    String? phone,
  }) = _Profile;

  factory Profile.fromJson(Map<String, dynamic> json) =>
      _$ProfileFromJson(json);

  /// 名稱為空：尚未完成 S03 建立個人資料
  bool get needsOnboarding => displayName.trim().isEmpty;
}
