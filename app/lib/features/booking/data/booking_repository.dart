import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/error/app_exception.dart';
import '../../../core/supabase/supabase_client_provider.dart';
import '../domain/booking.dart';

part 'booking_repository.g.dart';

/// 預約。讀取靠 RLS（客人本人或該店擁有者，docs/03 §7）；
/// 建立與狀態變更一律經由 RPC（docs/02 §2、docs/06 §3），App 不能直接寫入 bookings。
abstract interface class BookingRepository {
  /// create_booking：[startsAt] 為選定時段的開始時間
  Future<Booking> create({
    required String shopId,
    required String serviceId,
    required DateTime startsAt,
    String? note,
  });

  /// 一筆預約（含店家資料）；不存在或沒有權限時為 null
  Future<Booking?> fetch(String bookingId);

  /// 客人自己的預約（含店家資料），依開始時間排序
  Future<List<Booking>> fetchMine(String customerId);

  /// 店家的預約，依開始時間排序；可限定狀態與開始時間範圍 [from, to)
  Future<List<Booking>> fetchForShop(
    String shopId, {
    List<BookingStatus>? statuses,
    DateTime? from,
    DateTime? to,
  });

  /// 客人名稱（public_profiles，只看得到與自己有預約關係的人）
  Future<Map<String, String>> fetchCustomerNames(Iterable<String> customerIds);

  Future<Booking> confirm(String bookingId);
  Future<Booking> reject(String bookingId, {String? reason});
  Future<Booking> cancel(String bookingId, {String? reason});
  Future<Booking> markNoShow(String bookingId);
}

class SupabaseBookingRepository implements BookingRepository {
  SupabaseBookingRepository(this._client);

  final SupabaseClient _client;

  static const _columns =
      'id, shop_id, customer_id, service_id, service_name, duration_minutes, '
      'price, starts_at, ends_at, status, expires_at, customer_note, '
      'cancelled_by, cancel_reason, confirmed_at, closed_at, created_at, '
      'shops(id, name, timezone, address, phone)';

  @override
  Future<Booking> create({
    required String shopId,
    required String serviceId,
    required DateTime startsAt,
    String? note,
  }) => _rpc('create_booking', {
    'p_shop_id': shopId,
    'p_service_id': serviceId,
    'p_starts_at': startsAt.toUtc().toIso8601String(),
    'p_note': note,
  });

  @override
  Future<Booking?> fetch(String bookingId) => _guard(() async {
    final row = await _client
        .from('bookings')
        .select(_columns)
        .eq('id', bookingId)
        .maybeSingle();
    return row == null ? null : Booking.fromJson(row);
  });

  @override
  Future<List<Booking>> fetchMine(String customerId) => _guard(() async {
    final rows = await _client
        .from('bookings')
        .select(_columns)
        .eq('customer_id', customerId)
        .order('starts_at');
    return rows.map(Booking.fromJson).toList();
  });

  @override
  Future<List<Booking>> fetchForShop(
    String shopId, {
    List<BookingStatus>? statuses,
    DateTime? from,
    DateTime? to,
  }) => _guard(() async {
    var query = _client.from('bookings').select(_columns).eq('shop_id', shopId);
    if (statuses != null) {
      query = query.inFilter('status', [
        for (final s in statuses) _statusValue(s),
      ]);
    }
    if (from != null) {
      query = query.gte('starts_at', from.toUtc().toIso8601String());
    }
    if (to != null) {
      query = query.lt('starts_at', to.toUtc().toIso8601String());
    }
    final rows = await query.order('starts_at');
    return rows.map(Booking.fromJson).toList();
  });

  @override
  Future<Map<String, String>> fetchCustomerNames(
    Iterable<String> customerIds,
  ) => _guard(() async {
    final ids = customerIds.toSet().toList();
    if (ids.isEmpty) return {};
    final rows = await _client
        .from('public_profiles')
        .select('id, display_name')
        .inFilter('id', ids);
    return {
      for (final r in rows) r['id'] as String: r['display_name'] as String,
    };
  });

  @override
  Future<Booking> confirm(String bookingId) =>
      _rpc('confirm_booking', {'p_booking_id': bookingId});

  @override
  Future<Booking> reject(String bookingId, {String? reason}) =>
      _rpc('reject_booking', {'p_booking_id': bookingId, 'p_reason': reason});

  @override
  Future<Booking> cancel(String bookingId, {String? reason}) =>
      _rpc('cancel_booking', {'p_booking_id': bookingId, 'p_reason': reason});

  @override
  Future<Booking> markNoShow(String bookingId) =>
      _rpc('mark_no_show', {'p_booking_id': bookingId});

  /// 狀態變更的 RPC 回傳一筆 bookings；店家資料不在其中，畫面需要時再查一次
  Future<Booking> _rpc(String name, Map<String, dynamic> params) => _guard(
    () async {
      final row = await _client.rpc<Map<String, dynamic>>(name, params: params);
      return Booking.fromJson(row);
    },
  );

  static String _statusValue(BookingStatus s) =>
      s == BookingStatus.noShow ? 'no_show' : s.name;

  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } catch (e) {
      throw AppException.from(e);
    }
  }
}

@Riverpod(keepAlive: true)
BookingRepository bookingRepository(Ref ref) =>
    SupabaseBookingRepository(ref.watch(supabaseClientProvider));
