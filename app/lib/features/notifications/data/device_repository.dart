import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/error/app_exception.dart';
import '../../../core/supabase/supabase_client_provider.dart';

part 'device_repository.g.dart';

/// 推播 token（docs/06 §6）。devices 表只經由 RPC 寫入。
abstract interface class DeviceRepository {
  Future<void> register(String token, {required String platform});
  Future<void> unregister(String token);
}

class SupabaseDeviceRepository implements DeviceRepository {
  SupabaseDeviceRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<void> register(String token, {required String platform}) => _guard(
    () => _client.rpc<void>(
      'register_device',
      params: {'p_fcm_token': token, 'p_platform': platform},
    ),
  );

  @override
  Future<void> unregister(String token) => _guard(
    () =>
        _client.rpc<void>('unregister_device', params: {'p_fcm_token': token}),
  );

  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } catch (e) {
      throw AppException.from(e);
    }
  }
}

@Riverpod(keepAlive: true)
DeviceRepository deviceRepository(Ref ref) =>
    SupabaseDeviceRepository(ref.watch(supabaseClientProvider));
