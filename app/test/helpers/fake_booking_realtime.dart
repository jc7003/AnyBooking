import 'dart:async';

import 'package:anybooking/features/booking/data/booking_realtime.dart';

/// 測試用：呼叫 [emitCustomer]／[emitShop] 模擬資料庫的變更事件
class FakeBookingRealtime implements BookingRealtime {
  final _customer = StreamController<String>.broadcast();
  final _shop = StreamController<String>.broadcast();

  void emitCustomer(String customerId) => _customer.add(customerId);
  void emitShop(String shopId) => _shop.add(shopId);

  @override
  Stream<void> watchCustomer(String customerId) =>
      _customer.stream.where((id) => id == customerId);

  @override
  Stream<void> watchShop(String shopId) =>
      _shop.stream.where((id) => id == shopId);
}
