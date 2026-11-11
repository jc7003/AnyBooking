import 'package:freezed_annotation/freezed_annotation.dart';

part 'auth_user.freezed.dart';

/// 目前登入的使用者（只放 App 需要的欄位，不外露 Supabase 型別）。
@freezed
abstract class AuthUser with _$AuthUser {
  const factory AuthUser({required String id, String? email}) = _AuthUser;
}
