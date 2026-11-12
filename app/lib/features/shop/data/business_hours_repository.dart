import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/error/app_exception.dart';
import '../../../core/supabase/supabase_client_provider.dart';
import '../domain/business_hours.dart';

part 'business_hours_repository.g.dart';

/// 營業時間。讀取直接查表；儲存經由 RPC save_business_hours，
/// 在同一個交易中取代整週（docs/06 §11）。
abstract interface class BusinessHoursRepository {
  Future<WeekHours> fetch(String shopId);

  /// 取代自己店家的全部時段，回傳儲存後的結果
  Future<WeekHours> save(WeekHours hours);
}

class SupabaseBusinessHoursRepository implements BusinessHoursRepository {
  SupabaseBusinessHoursRepository(this._client);

  final SupabaseClient _client;

  static WeekHours _fromRows(List<Map<String, dynamic>> rows) {
    var week = const WeekHours();
    final grouped = <int, List<HourRange>>{};
    for (final row in rows) {
      grouped
          .putIfAbsent(row['weekday'] as int, () => [])
          .add(
            HourRange.parse(
              row['open_time'] as String,
              row['close_time'] as String,
            ),
          );
    }
    grouped.forEach((day, ranges) => week = week.withDay(day, ranges));
    return week;
  }

  @override
  Future<WeekHours> fetch(String shopId) => _guard(() async {
    final rows = await _client
        .from('business_hours')
        .select('weekday, open_time, close_time')
        .eq('shop_id', shopId)
        .order('weekday')
        .order('open_time');
    return _fromRows(rows);
  });

  @override
  Future<WeekHours> save(WeekHours hours) => _guard(() async {
    final payload = [
      for (final day in weekdays)
        for (final range in hours.of(day))
          {
            'weekday': day,
            'open_time': formatMinutes(range.open),
            'close_time': formatMinutes(range.close),
          },
    ];
    final rows = await _client.rpc<List<dynamic>>(
      'save_business_hours',
      params: {'p_hours': payload},
    );
    return _fromRows(rows.cast<Map<String, dynamic>>());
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
BusinessHoursRepository businessHoursRepository(Ref ref) =>
    SupabaseBusinessHoursRepository(ref.watch(supabaseClientProvider));
