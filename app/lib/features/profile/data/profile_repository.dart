import 'dart:typed_data';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/error/app_error_code.dart';
import '../../../core/error/app_exception.dart';
import '../../../core/supabase/supabase_client_provider.dart';
import '../../auth/data/auth_repository.dart';
import '../domain/profile.dart';

part 'profile_repository.g.dart';

/// 自己的 profile。RLS 只允許讀寫自己的資料（docs/03 §7）。
abstract interface class ProfileRepository {
  Future<Profile> fetchMine(String userId);

  Future<Profile> updateMine(
    String userId, {
    required String displayName,
    String? phone,
  });

  /// 上傳新的大頭貼並更新 `avatar_path`，刪除舊檔（docs/03 §7.2）
  Future<Profile> uploadAvatar(
    Profile profile, {
    required Uint8List bytes,
    required String fileExtension,
  });

  /// 移除大頭貼：`avatar_path = null` 並刪除檔案
  Future<Profile> removeAvatar(Profile profile);

  /// 大頭貼的公開網址
  String avatarUrl(String path);
}

class SupabaseProfileRepository implements ProfileRepository {
  SupabaseProfileRepository(this._client);

  final SupabaseClient _client;

  static const _columns = 'id, display_name, avatar_path, phone';

  @override
  Future<Profile> fetchMine(String userId) => _guard(() async {
    final row = await _client
        .from('profiles')
        .select(_columns)
        .eq('id', userId)
        .single();
    return Profile.fromJson(row);
  });

  @override
  Future<Profile> updateMine(
    String userId, {
    required String displayName,
    String? phone,
  }) => _guard(() async {
    final row = await _client
        .from('profiles')
        .update({'display_name': displayName, 'phone': phone})
        .eq('id', userId)
        .select(_columns)
        .single();
    return Profile.fromJson(row);
  });

  static const _avatarBucket = 'avatars';

  static const _contentTypes = {
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'webp': 'image/webp',
  };

  @override
  Future<Profile> uploadAvatar(
    Profile profile, {
    required Uint8List bytes,
    required String fileExtension,
  }) => _guard(() async {
    final ext = fileExtension.toLowerCase();
    final contentType = _contentTypes[ext];
    // bucket 也會擋，先在 App 端檢查可以給出明確的錯誤
    if (contentType == null) {
      throw const AppException(AppErrorCode.invalidInput);
    }
    // 每次用新檔名，避免手機快取到舊圖；第一層資料夾必須是自己的 id（Storage policy）
    final path = '${profile.id}/${DateTime.now().millisecondsSinceEpoch}.$ext';
    await _client.storage
        .from(_avatarBucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType),
        );
    final updated = await _setAvatarPath(profile.id, path);
    await _removeFile(profile.avatarPath, keep: path);
    return updated;
  });

  @override
  Future<Profile> removeAvatar(Profile profile) => _guard(() async {
    final updated = await _setAvatarPath(profile.id, null);
    await _removeFile(profile.avatarPath);
    return updated;
  });

  @override
  String avatarUrl(String path) =>
      _client.storage.from(_avatarBucket).getPublicUrl(path);

  Future<Profile> _setAvatarPath(String userId, String? path) async {
    final row = await _client
        .from('profiles')
        .update({'avatar_path': path})
        .eq('id', userId)
        .select(_columns)
        .single();
    return Profile.fromJson(row);
  }

  /// 舊檔刪除失敗不影響結果（只是多佔一點空間）
  Future<void> _removeFile(String? path, {String? keep}) async {
    if (path == null || path == keep) return;
    try {
      await _client.storage.from(_avatarBucket).remove([path]);
    } catch (_) {}
  }

  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } catch (e) {
      throw AppException.from(e);
    }
  }
}

@Riverpod(keepAlive: true)
ProfileRepository profileRepository(Ref ref) =>
    SupabaseProfileRepository(ref.watch(supabaseClientProvider));

/// 目前登入者的 profile；未登入時為 null。登入者改變時自動重新讀取。
@Riverpod(keepAlive: true)
Future<Profile?> myProfile(Ref ref) async {
  // 等登入狀態確定後再讀取；登入者改變時重新執行
  final user = await ref.watch(authUserProvider.future);
  if (user == null) return null;
  return ref.read(profileRepositoryProvider).fetchMine(user.id);
}
