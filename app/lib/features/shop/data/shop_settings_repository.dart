import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/error/app_exception.dart';
import '../../../core/supabase/supabase_client_provider.dart';
import '../domain/shop_settings.dart';

part 'shop_settings_repository.g.dart';

/// 預約規則。建立店家時由 trigger 建立預設值；擁有者可更新（docs/03 §7）。
abstract interface class ShopSettingsRepository {
  Future<ShopSettings> fetch(String shopId);

  Future<ShopSettings> update(ShopSettings settings);
}

class SupabaseShopSettingsRepository implements ShopSettingsRepository {
  SupabaseShopSettingsRepository(this._client);

  final SupabaseClient _client;

  static const _columns =
      'shop_id, booking_window_months, buffer_minutes, lead_time_mode, '
      'lead_time_minutes, lead_time_prev_day_at, confirm_timeout_hours, '
      'daily_limit_per_customer';

  @override
  Future<ShopSettings> fetch(String shopId) => _guard(() async {
    final row = await _client
        .from('shop_settings')
        .select(_columns)
        .eq('shop_id', shopId)
        .single();
    return ShopSettings.fromJson(row);
  });

  @override
  Future<ShopSettings> update(ShopSettings settings) => _guard(() async {
    final json = settings.toJson()..remove('shop_id');
    final row = await _client
        .from('shop_settings')
        .update(json)
        .eq('shop_id', settings.shopId)
        .select(_columns)
        .single();
    return ShopSettings.fromJson(row);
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
ShopSettingsRepository shopSettingsRepository(Ref ref) =>
    SupabaseShopSettingsRepository(ref.watch(supabaseClientProvider));
