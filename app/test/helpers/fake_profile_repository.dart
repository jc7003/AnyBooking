import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/profile/data/profile_repository.dart';
import 'package:anybooking/features/profile/domain/profile.dart';

/// 測試用：在記憶體中保存 profile。
class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository({this.displayName = '測試用戶'});

  String displayName;
  String? _phone;

  AppException? nextError;
  final calls = <String>[];

  @override
  Future<Profile> fetchMine(String userId) async {
    calls.add('fetch');
    return Profile(id: userId, displayName: displayName, phone: _phone);
  }

  @override
  Future<Profile> updateMine(
    String userId, {
    required String displayName,
    String? phone,
  }) async {
    calls.add('update:$displayName:$phone');
    final error = nextError;
    if (error != null) {
      nextError = null;
      throw error;
    }
    this.displayName = displayName;
    _phone = phone;
    return Profile(id: userId, displayName: displayName, phone: phone);
  }
}
