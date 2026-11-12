import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/shop/data/business_hours_repository.dart';
import 'package:anybooking/features/shop/domain/business_hours.dart';

class FakeBusinessHoursRepository implements BusinessHoursRepository {
  FakeBusinessHoursRepository([this.stored = const WeekHours()]);

  WeekHours stored;
  AppException? nextError;
  var saveCount = 0;

  @override
  Future<WeekHours> fetch(String shopId) async => stored;

  @override
  Future<WeekHours> save(WeekHours hours) async {
    saveCount++;
    final error = nextError;
    if (error != null) {
      nextError = null;
      throw error;
    }
    stored = hours;
    return hours;
  }
}
