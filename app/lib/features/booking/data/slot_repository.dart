import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/error/app_exception.dart';
import '../../../core/supabase/supabase_client_provider.dart';
import '../../../core/time/shop_time.dart';
import '../domain/slots.dart';

part 'slot_repository.g.dart';

/// 時段查詢（docs/05 §1）。日期一律是店家時區的日期。
abstract interface class SlotRepository {
  /// [month] 所在月份每一天的狀態
  Future<Map<DateTime, DayStatus>> fetchMonth(
    String shopId,
    String serviceId,
    DateTime month,
  );

  Future<DaySlots> fetchDay(String shopId, String serviceId, DateTime date);
}

class SupabaseSlotRepository implements SlotRepository {
  SupabaseSlotRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<Map<DateTime, DayStatus>> fetchMonth(
    String shopId,
    String serviceId,
    DateTime month,
  ) => _guard(() async {
    final rows = await _client.rpc<List<dynamic>>(
      'get_available_dates',
      params: {
        'p_shop_id': shopId,
        'p_service_id': serviceId,
        'p_month': dateParam(DateTime(month.year, month.month)),
      },
    );
    return {
      for (final row in rows.cast<Map<String, dynamic>>())
        DateTime.parse(row['date'] as String): DayStatus.parse(
          row['day_status'] as String,
        ),
    };
  });

  @override
  Future<DaySlots> fetchDay(String shopId, String serviceId, DateTime date) =>
      _guard(() async {
        final json = await _client.rpc<Map<String, dynamic>>(
          'get_available_slots',
          params: {
            'p_shop_id': shopId,
            'p_service_id': serviceId,
            'p_date': dateParam(date),
          },
        );
        return DaySlots(
          date: dateOnly(date),
          status: DayStatus.parse(json['day_status'] as String),
          slots: [
            for (final s
                in (json['slots'] as List).cast<Map<String, dynamic>>())
              TimeSlot.fromJson(s),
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
SlotRepository slotRepository(Ref ref) =>
    SupabaseSlotRepository(ref.watch(supabaseClientProvider));
