import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/domain/auth_user.dart';
import 'package:anybooking/features/shop/data/business_hours_repository.dart';
import 'package:anybooking/features/shop/data/shop_repository.dart';
import 'package:anybooking/features/shop/domain/business_hours.dart';
import 'package:anybooking/features/shop/ui/hours/business_hours_view_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_shop_repository.dart';

class FakeBusinessHoursRepository implements BusinessHoursRepository {
  FakeBusinessHoursRepository(this.stored);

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

HourRange r(String open, String close) => HourRange.parse(open, close);

void main() {
  late FakeBusinessHoursRepository repository;
  late ProviderContainer container;

  setUp(() {
    repository = FakeBusinessHoursRepository(
      const WeekHours().withDay(2, [r('10:00', '12:00')]),
    );
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(signedInAs: const AuthUser(id: 'u1')),
        ),
        shopRepositoryProvider.overrideWithValue(
          FakeShopRepository(shop: testShop()),
        ),
        businessHoursRepositoryProvider.overrideWithValue(repository),
      ],
      retry: (_, _) => null,
    );
    container.listen(businessHoursViewModelProvider, (_, _) {});
  });
  tearDown(() => container.dispose());

  BusinessHoursViewModel viewModel() =>
      container.read(businessHoursViewModelProvider.notifier);
  Future<BusinessHoursState> load() =>
      container.read(businessHoursViewModelProvider.future);
  BusinessHoursState state() =>
      container.read(businessHoursViewModelProvider).requireValue;

  test('loads saved hours; nothing to save yet', () async {
    final s = await load();
    expect(s.draft.of(2), [r('10:00', '12:00')]);
    expect(s.isDirty, isFalse);
    expect(s.canSave, isFalse);
  });

  test('adding a range appends after the last one', () async {
    await load();
    viewModel().addRange(2);
    expect(state().draft.of(2), [r('10:00', '12:00'), r('12:00', '13:00')]);
    viewModel().addRange(1);
    expect(state().draft.of(1), [r('10:00', '19:00')]);
    expect(state().isDirty, isTrue);
  });

  test('overlapping edit shows the issue and blocks saving', () async {
    await load();
    viewModel().addRange(2); // 12:00–13:00
    viewModel().updateRange(2, 1, open: 11 * 60 + 30); // 11:30–13:00
    expect(state().draft.issueOf(2), DayHoursIssue.overlap);
    expect(state().canSave, isFalse);
    await viewModel().save();
    expect(repository.saveCount, 0);
  });

  test('copy to other days then save', () async {
    await load();
    viewModel().copyDay(2, [3, 4]);
    expect(state().draft.of(4), [r('10:00', '12:00')]);
    await viewModel().save();
    expect(repository.saveCount, 1);
    expect(repository.stored.rangeCount, 3);
    expect(state().isDirty, isFalse);
    expect(state().savedCount, 1);
  });

  test('removing every range makes the day closed', () async {
    await load();
    viewModel().removeRange(2, 0);
    expect(state().draft.of(2), isEmpty);
    await viewModel().save();
    expect(repository.stored.rangeCount, 0);
  });

  test('save failure keeps the draft and shows the error', () async {
    await load();
    viewModel().addRange(5);
    repository.nextError = const AppException(AppErrorCode.invalidInput);
    await viewModel().save();
    expect(state().error, AppErrorCode.invalidInput);
    expect(state().isDirty, isTrue);
    expect(state().draft.of(5), isNotEmpty);
  });
}
