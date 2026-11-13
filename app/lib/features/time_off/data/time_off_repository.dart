import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/error/app_exception.dart';
import '../../../core/supabase/supabase_client_provider.dart';
import '../domain/time_off.dart';

part 'time_off_repository.g.dart';

/// 請假（docs/06 §4、docs/08 §2）。列表與刪除直接查表（RLS：擁有者、刪除限尚未開始）；
/// 新增一律經由 RPC（會一併取消受影響的預約）。
abstract interface class TimeOffRepository {
  /// 尚未結束的請假，依開始時間
  Future<List<TimeOff>> fetchUpcoming(String shopId, {required DateTime now});

  Future<void> delete(String timeOffId);

  Future<List<AffectedBooking>> preview(DateTime start, DateTime end);

  Future<TimeOffResult> create(
    DateTime start,
    DateTime end, {
    String? reason,
    String? messageToCustomers,
  });
}

class SupabaseTimeOffRepository implements TimeOffRepository {
  SupabaseTimeOffRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<TimeOff>> fetchUpcoming(String shopId, {required DateTime now}) =>
      _guard(() async {
        final rows = await _client
            .from('time_off')
            .select('id, starts_at, ends_at, reason')
            .eq('shop_id', shopId)
            .gt('ends_at', now.toUtc().toIso8601String())
            .order('starts_at');
        return rows.map(TimeOff.fromJson).toList();
      });

  @override
  Future<void> delete(String timeOffId) =>
      _guard(() => _client.from('time_off').delete().eq('id', timeOffId));

  @override
  Future<List<AffectedBooking>> preview(DateTime start, DateTime end) =>
      _guard(() async {
        final rows = await _client.rpc<List<dynamic>>(
          'preview_time_off',
          params: {
            'p_starts_at': start.toUtc().toIso8601String(),
            'p_ends_at': end.toUtc().toIso8601String(),
          },
        );
        return [
          for (final r in rows)
            AffectedBooking.fromJson(r as Map<String, dynamic>),
        ];
      });

  @override
  Future<TimeOffResult> create(
    DateTime start,
    DateTime end, {
    String? reason,
    String? messageToCustomers,
  }) => _guard(() async {
    final row = await _client.rpc<Map<String, dynamic>>(
      'create_time_off',
      params: {
        'p_starts_at': start.toUtc().toIso8601String(),
        'p_ends_at': end.toUtc().toIso8601String(),
        'p_reason': reason,
        'p_message_to_customers': messageToCustomers,
      },
    );
    return TimeOffResult(
      timeOffId: row['time_off_id'] as String,
      cancelledBookingIds: [
        for (final id in row['cancelled_booking_ids'] as List<dynamic>)
          id as String,
      ],
    );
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
TimeOffRepository timeOffRepository(Ref ref) =>
    SupabaseTimeOffRepository(ref.watch(supabaseClientProvider));
