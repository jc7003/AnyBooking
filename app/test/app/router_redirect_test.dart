import 'package:anybooking/app/router.dart';
import 'package:anybooking/features/mode/data/app_mode_repository.dart';
import 'package:anybooking/features/profile/domain/profile.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// appRedirect：登入流程導走分享連結時要記下來（docs/09 §4.3）
void main() {
  const complete = AsyncData<Profile?>(Profile(id: 'u1', displayName: '小明'));
  const blank = AsyncData<Profile?>(Profile(id: 'u1', displayName: ''));
  const loading = AsyncLoading<Profile?>();

  late List<String> deferred;
  setUp(() => deferred = []);

  String? redirect(
    String location, {
    bool loggedIn = true,
    AsyncValue<Profile?> profile = complete,
    AppMode mode = AppMode.customer,
  }) => appRedirect(
    location: location,
    defer: deferred.add,
    loggedIn: loggedIn,
    profile: profile,
    mode: mode,
  );

  test('logged out: a share link goes to login and is remembered', () {
    expect(redirect('/s/abcd1234', loggedIn: false), Routes.login);
    expect(deferred, ['/s/abcd1234']);
  });

  test('profile still loading: a share link waits on the splash screen', () {
    expect(redirect('/s/abcd1234', profile: loading), Routes.splash);
    expect(deferred, ['/s/abcd1234']);
  });

  test('profile not set up: a share link waits for onboarding', () {
    expect(redirect('/s/abcd1234', profile: blank), Routes.onboardingProfile);
    expect(deferred, ['/s/abcd1234']);
  });

  test('ready: a share link opens directly in either mode', () {
    expect(redirect('/s/abcd1234'), isNull);
    expect(redirect('/s/abcd1234', mode: AppMode.merchant), isNull);
    expect(deferred, isEmpty);
  });

  test('other routes are not remembered', () {
    expect(redirect('/bookings/b1', loggedIn: false), Routes.login);
    expect(redirect(Routes.home, profile: loading), Routes.splash);
    expect(deferred, isEmpty);
  });

  test('existing rules are unchanged', () {
    expect(redirect(Routes.splash), Routes.home);
    expect(redirect(Routes.login), Routes.home);
    expect(redirect(Routes.home, mode: AppMode.merchant), Routes.merchantToday);
    expect(redirect(Routes.loginVerify, loggedIn: false), isNull);
  });
}
