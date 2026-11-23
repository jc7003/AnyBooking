import 'package:anybooking/app/telemetry_user_sync.dart';
import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/core/telemetry/telemetry.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/domain/auth_user.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_telemetry.dart';

void main() {
  group('telemetryUserSync (docs/02 §9)', () {
    test('sets the user UUID on login and clears it on logout', () async {
      final auth = FakeAuthRepository(signedInAs: const AuthUser(id: 'u1'));
      final telemetry = FakeTelemetry();
      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          telemetryProvider.overrideWithValue(telemetry),
        ],
      );
      addTearDown(container.dispose);
      container.listen(telemetryUserSyncProvider, (_, _) {});
      await container.read(authUserProvider.future);
      // 等 authUser 開始監聽之後的登入狀態變化
      await pumpEventQueue();
      expect(telemetry.userIds, ['u1']);

      await auth.signOut();
      await pumpEventQueue();
      expect(telemetry.userIds, ['u1', null]);
    });
  });

  group('AppException.onUnknown', () {
    final reported = <Object>[];
    setUp(() {
      reported.clear();
      AppException.onUnknown = (error, _) => reported.add(error);
    });
    tearDown(() => AppException.onUnknown = null);

    test('reports errors that become unknown', () {
      final error = StateError('boom');
      expect(AppException.from(error).code, AppErrorCode.unknown);
      expect(reported, [error]);
    });

    test('does not report expected errors', () {
      AppException.from(
        const PostgrestException(message: 'SLOT_UNAVAILABLE', code: 'P0001'),
      );
      AppException.from(const AppException(AppErrorCode.unknown));
      expect(reported, isEmpty);
    });
  });

  test('NoopTelemetry is used when Firebase is not set up', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(telemetryProvider), isA<NoopTelemetry>());
  });
}
