import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/shop/data/shop_settings_repository.dart';
import 'package:anybooking/features/shop/domain/shop_settings.dart';

class FakeShopSettingsRepository implements ShopSettingsRepository {
  FakeShopSettingsRepository([this.stored = defaultShopSettings]);

  ShopSettings stored;
  AppException? nextError;
  var updateCount = 0;

  @override
  Future<ShopSettings> fetch(String shopId) async => stored;

  @override
  Future<ShopSettings> update(ShopSettings settings) async {
    updateCount++;
    final error = nextError;
    if (error != null) {
      nextError = null;
      throw error;
    }
    return stored = settings;
  }
}

/// 預設值（docs/01 §2.3）
const defaultShopSettings = ShopSettings(
  shopId: 'shop-1',
  bookingWindowMonths: 3,
  bufferMinutes: 10,
  leadTimeMode: LeadTimeMode.minutesBefore,
  leadTimeMinutes: 120,
  leadTimePrevDayAt: '21:00:00',
  confirmTimeoutHours: 12,
  dailyLimitPerCustomer: 1,
);
