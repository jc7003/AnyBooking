import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
