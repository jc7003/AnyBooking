import 'dart:typed_data';

import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/profile/data/profile_repository.dart';
import 'package:anybooking/features/profile/domain/profile.dart';

/// 測試用：在記憶體中保存 profile。
class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository({this.displayName = '測試用戶'});

  String displayName;
  String? _phone;
  String? avatarPath;

  AppException? nextError;
  final calls = <String>[];

  @override
  Future<Profile> fetchMine(String userId) async {
    calls.add('fetch');
    return Profile(
      id: userId,
      displayName: displayName,
      phone: _phone,
      avatarPath: avatarPath,
    );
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
    return Profile(
      id: userId,
      displayName: displayName,
      phone: phone,
      avatarPath: avatarPath,
    );
  }

  void _throwIfNeeded() {
    final error = nextError;
    if (error != null) {
      nextError = null;
      throw error;
    }
  }

  @override
  Future<Profile> uploadAvatar(
    Profile profile, {
    required Uint8List bytes,
    required String fileExtension,
  }) async {
    calls.add('uploadAvatar:${bytes.length}:$fileExtension');
    _throwIfNeeded();
    avatarPath = '${profile.id}/new.$fileExtension';
    return profile.copyWith(avatarPath: avatarPath);
  }

  @override
  Future<Profile> removeAvatar(Profile profile) async {
    calls.add('removeAvatar');
    _throwIfNeeded();
    avatarPath = null;
    return profile.copyWith(avatarPath: null);
  }

  @override
  String avatarUrl(String path) => 'https://storage.test/avatars/$path';
}
