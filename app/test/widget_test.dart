import 'package:anybooking/app/app.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/domain/auth_user.dart';
import 'package:anybooking/features/booking/data/booking_realtime.dart';
import 'package:anybooking/features/chat/data/chat_repository.dart';
import 'package:anybooking/features/booking/data/booking_repository.dart';
import 'package:anybooking/features/calendar_sync/data/calendar_sync_controller.dart';
import 'package:anybooking/features/shop/data/business_hours_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anybooking/features/profile/data/profile_repository.dart';

import 'package:anybooking/features/mode/data/app_mode_repository.dart';
import 'package:anybooking/features/notifications/data/device_repository.dart';
import 'package:anybooking/features/notifications/data/notification_repository.dart';
import 'package:anybooking/features/notifications/data/push_messaging.dart';
import 'package:anybooking/features/notifications/domain/push_message.dart';
import 'package:anybooking/features/settings/ui/settings/settings_view.dart';
import 'package:anybooking/features/shop/data/shop_repository.dart';

import 'helpers/fake_app_mode_repository.dart';
import 'helpers/fake_auth_repository.dart';
import 'helpers/fake_booking_realtime.dart';
import 'helpers/fake_booking_repository.dart';
import 'helpers/fake_calendar_gateway.dart';
import 'helpers/fake_calendar_preferences.dart';
import 'helpers/fake_business_hours_repository.dart';
import 'helpers/fake_notification_repository.dart';
import 'helpers/fake_chat_repository.dart';
import 'helpers/fake_profile_repository.dart';
import 'helpers/fake_push.dart';
import 'helpers/fake_shop_repository.dart';

Future<FakeAuthRepository> pumpApp(
  WidgetTester tester, {
  AuthUser? user,
  String displayName = '測試用戶',
  FakeShopRepository? shops,
  FakeAppModeRepository? modes,
  FakePushMessaging? push,
  FakeNotificationRepository? notifications,
  FakeChatRepository? chats,
}) async {
  final repository = FakeAuthRepository(signedInAs: user);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(repository),
        profileRepositoryProvider.overrideWithValue(
          FakeProfileRepository(displayName: displayName),
        ),
        shopRepositoryProvider.overrideWithValue(shops ?? FakeShopRepository()),
        appModeRepositoryProvider.overrideWithValue(
          modes ?? FakeAppModeRepository(),
        ),
        bookingRepositoryProvider.overrideWithValue(FakeBookingRepository()),
        businessHoursRepositoryProvider.overrideWithValue(
          FakeBusinessHoursRepository(),
        ),
        pushMessagingProvider.overrideWithValue(push ?? FakePushMessaging()),
        deviceRepositoryProvider.overrideWithValue(FakeDeviceRepository()),
        notificationRepositoryProvider.overrideWithValue(
          notifications ?? FakeNotificationRepository(),
        ),
        chatRepositoryProvider.overrideWithValue(chats ?? FakeChatRepository()),
        calendarGatewayProvider.overrideWithValue(FakeCalendarGateway()),
        bookingRealtimeProvider.overrideWithValue(FakeBookingRealtime()),
        calendarPreferencesProvider.overrideWithValue(
          FakeCalendarPreferences(),
        ),
      ],
      child: const AnyBookingApp(),
    ),
  );
  await tester.pumpAndSettle();
  return repository;
}

/// M02 的標題是「今日 M/d（E）」
Finder todayAppBar() => find.descendant(
  of: find.byType(AppBar),
  matching: find.textContaining(RegExp(r'^今日 \d+/\d+')),
);

Finder navTab(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

void main() {
  testWidgets('bell shows unread count and opens the notification center', (
    tester,
  ) async {
    final notifications = FakeNotificationRepository([
      testNotification(1, readAt: DateTime.utc(2026)),
      testNotification(2, title: '新預約待確認'),
    ]);
    await pumpApp(
      tester,
      user: const AuthUser(id: 'u1'),
      notifications: notifications,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('notifications.bell')),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('notifications.bell')));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, '通知'), findsOneWidget);
    expect(find.text('新預約待確認'), findsOneWidget);

    await tester.tap(find.byKey(const Key('notification.2')));
    await tester.pumpAndSettle();
    expect(notifications.calls, contains('markRead [2]'));
    expect(find.widgetWithText(AppBar, '預約詳情'), findsOneWidget);
  });

  testWidgets('mark all read hides the button', (tester) async {
    await pumpApp(
      tester,
      user: const AuthUser(id: 'u1'),
      notifications: FakeNotificationRepository([testNotification(1)]),
    );
    await tester.tap(find.byKey(const Key('notifications.bell')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('notifications.markAllRead')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('notifications.markAllRead')), findsNothing);
  });

  group('push notifications (docs/07 §2.2)', () {
    const message = PushMessage(
      title: '預約已確認',
      body: '阿哲理髮 已確認 11/14（五）14:00 剪髮',
      route: '/bookings/b1',
    );

    testWidgets('foreground push shows a banner that opens the route', (
      tester,
    ) async {
      final push = FakePushMessaging();
      await pumpApp(
        tester,
        user: const AuthUser(id: 'u1'),
        push: push,
      );

      push.foreground.add(message);
      await tester.pumpAndSettle();
      expect(find.text('預約已確認\n阿哲理髮 已確認 11/14（五）14:00 剪髮'), findsOneWidget);

      await tester.tap(find.widgetWithText(SnackBarAction, '查看'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, '預約詳情'), findsOneWidget);
    });

    testWidgets('no banner for a push about the screen already open', (
      tester,
    ) async {
      final push = FakePushMessaging();
      await pumpApp(
        tester,
        user: const AuthUser(id: 'u1'),
        push: push,
      );
      push.opened.add(message);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, '預約詳情'), findsOneWidget);

      push.foreground.add(message);
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('tapping a notification in the background opens the route', (
      tester,
    ) async {
      final push = FakePushMessaging();
      await pumpApp(
        tester,
        user: const AuthUser(id: 'u1'),
        push: push,
      );

      push.opened.add(message);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, '預約詳情'), findsOneWidget);
    });

    testWidgets('cold start opens the route after reaching the home screen', (
      tester,
    ) async {
      final push = FakePushMessaging()..initialMessage = message;
      await pumpApp(
        tester,
        user: const AuthUser(id: 'u1'),
        push: push,
      );
      expect(find.widgetWithText(AppBar, '預約詳情'), findsOneWidget);
    });

    testWidgets('cold start while logged out waits until after login', (
      tester,
    ) async {
      final push = FakePushMessaging()..initialMessage = message;
      await pumpApp(tester, push: push);
      expect(find.widgetWithText(AppBar, '登入'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('login.email')),
        'a@test.dev',
      );
      await tester.enterText(
        find.byKey(const Key('login.password')),
        'password123',
      );
      await tester.tap(find.byKey(const Key('login.submit')));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, '預約詳情'), findsOneWidget);
    });
  });

  testWidgets('chats tab shows unread badge and the conversation list', (
    tester,
  ) async {
    final chats = FakeChatRepository(
      conversations: [
        testConversation(
          'c1',
          customerId: 'u1',
          lastMessageAt: DateTime.utc(2026, 11, 12, 1),
          preview: '店家已確認預約',
        ),
      ],
    );
    await pumpApp(
      tester,
      user: const AuthUser(id: 'u1'),
      chats: chats,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('nav.chatsBadge')),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );
    await tester.tap(navTab('對話'));
    await tester.pumpAndSettle();
    expect(find.text('小明理髮'), findsOneWidget);
    expect(find.text('店家已確認預約'), findsOneWidget);
    expect(find.byKey(const Key('conversation.unread')), findsOneWidget);
  });

  testWidgets('logged-out users land on the login screen', (tester) async {
    await pumpApp(tester);
    expect(find.widgetWithText(AppBar, '登入'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('signing in goes to home, signing out returns to login', (
    tester,
  ) async {
    await pumpApp(tester);

    await tester.enterText(find.byKey(const Key('login.email')), 'a@test.dev');
    await tester.enterText(
      find.byKey(const Key('login.password')),
      'password123',
    );
    await tester.tap(find.byKey(const Key('login.submit')));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, '首頁'), findsOneWidget);

    await tester.tap(navTab('設定'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings.logout')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '登出'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, '登入'), findsOneWidget);
  });

  testWidgets('sign-up with a verification code goes to home (S02a)', (
    tester,
  ) async {
    final auth = await pumpApp(tester);
    auth.signUpResult = SignUpResult.confirmationRequired;

    await tester.tap(find.text('還沒有帳號？註冊'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('login.email')),
      'new@test.dev',
    );
    await tester.enterText(
      find.byKey(const Key('login.password')),
      'password123',
    );
    await tester.tap(find.byKey(const Key('login.submit')));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, '輸入驗證碼'), findsOneWidget);
    expect(find.textContaining('new@test.dev'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('verify.code')), '000000');
    await tester.pumpAndSettle();
    expect(find.text('驗證碼錯誤或已過期，請重新輸入或重新寄送'), findsOneWidget);

    // 輸入滿 6 位自動送出
    await tester.enterText(find.byKey(const Key('verify.code')), '123456');
    await tester.pumpAndSettle();
    expect(auth.calls.last, 'verify:new@test.dev:123456');
    expect(find.widgetWithText(AppBar, '首頁'), findsOneWidget);
  });

  testWidgets('forgot password resets with a code and signs in (S02b)', (
    tester,
  ) async {
    final auth = await pumpApp(tester);
    await tester.enterText(find.byKey(const Key('login.email')), 'a@test.dev');
    await tester.tap(find.byKey(const Key('login.forgotPassword')));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, '忘記密碼'), findsOneWidget);

    // S02 的 Email 已帶入
    await tester.tap(find.byKey(const Key('reset.send')));
    await tester.pumpAndSettle();
    expect(auth.calls.last, 'sendReset:a@test.dev');
    expect(find.textContaining('a@test.dev'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('reset.code')), '123456');
    await tester.enterText(
      find.byKey(const Key('reset.password')),
      'newpass456',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('reset.submit')));
    await tester.pumpAndSettle();
    expect(auth.newPassword, 'newpass456');
    expect(find.widgetWithText(AppBar, '首頁'), findsOneWidget);
    expect(find.text('密碼已更新'), findsOneWidget);
  });

  testWidgets('back from S02a returns to sign-in mode', (tester) async {
    final auth = await pumpApp(tester);
    auth.signUpResult = SignUpResult.confirmationRequired;

    await tester.tap(find.text('還沒有帳號？註冊'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('login.email')),
      'new@test.dev',
    );
    await tester.enterText(
      find.byKey(const Key('login.password')),
      'password123',
    );
    await tester.tap(find.byKey(const Key('login.submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('verify.back')));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, '登入'), findsOneWidget);
  });

  testWidgets('settings opens the profile page and saves the name (S10)', (
    tester,
  ) async {
    await pumpApp(
      tester,
      user: const AuthUser(id: 'u1', email: 'u1@test.dev'),
    );
    await tester.tap(navTab('設定'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings.profile')));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, '個人資料'), findsOneWidget);
    expect(find.text('u1@test.dev'), findsOneWidget);
    expect(find.byKey(const Key('profile.removeAvatar')), findsNothing);

    await tester.enterText(find.byKey(const Key('profile.name')), '新名字');
    await tester.tap(find.byKey(const Key('profile.save')));
    await tester.pumpAndSettle();
    expect(find.text('已儲存'), findsOneWidget);
  });

  testWidgets('settings opens notification settings (S11)', (tester) async {
    final push = FakePushMessaging(granted: false);
    await pumpApp(
      tester,
      user: const AuthUser(id: 'u1'),
      push: push,
    );
    await tester.tap(navTab('設定'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings.notifications')));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, '通知'), findsOneWidget);
    expect(find.text('已關閉'), findsOneWidget);
    await tester.tap(find.byKey(const Key('notificationSettings.enable')));
    await tester.pumpAndSettle();
    expect(push.calls, contains('openSystemSettings'));
  });

  testWidgets('deleting the account needs the email code (S09)', (
    tester,
  ) async {
    final auth = await pumpApp(
      tester,
      user: const AuthUser(id: 'u1', email: 'u1@test.dev'),
    );
    await tester.tap(navTab('設定'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('settings.deleteAccount')),
      100,
    );
    await tester.tap(find.byKey(const Key('settings.deleteAccount')));
    await tester.pumpAndSettle();
    expect(find.textContaining('u1@test.dev'), findsOneWidget);

    await tester.tap(find.byKey(const Key('deleteAccount.send')));
    await tester.pumpAndSettle();
    final delete = find.byKey(const Key('deleteAccount.delete'));
    expect(tester.widget<FilledButton>(delete).onPressed, isNull);

    await tester.enterText(
      find.byKey(const Key('deleteAccount.code')),
      '123456',
    );
    await tester.pump();
    await tester.tap(delete);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('deleteAccount.confirm')));
    await tester.pumpAndSettle();

    expect(auth.calls, contains('deleteAccount'));
    expect(find.widgetWithText(AppBar, '登入'), findsOneWidget);
    expect(find.text('帳號已刪除'), findsOneWidget);
  });

  testWidgets('logged-in users can switch between customer tabs', (
    tester,
  ) async {
    await pumpApp(tester, user: const AuthUser(id: 'u1'));
    expect(find.widgetWithText(AppBar, '首頁'), findsOneWidget);

    for (final tab in ['我的預約', '對話', '設定', '首頁']) {
      await tester.tap(navTab(tab));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, tab), findsOneWidget);
    }
  });

  testWidgets('users without a name must complete S03 before entering', (
    tester,
  ) async {
    await pumpApp(
      tester,
      user: const AuthUser(id: 'u1'),
      displayName: '',
    );
    expect(find.widgetWithText(AppBar, '建立個人資料'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);

    await tester.tap(find.byKey(const Key('onboarding.submit')));
    await tester.pumpAndSettle();
    expect(find.text('請輸入名稱'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('onboarding.name')), 'Owen');
    await tester.tap(find.byKey(const Key('onboarding.submit')));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, '首頁'), findsOneWidget);
  });

  testWidgets('settings lists every S07 item', (tester) async {
    await pumpApp(tester, user: const AuthUser(id: 'u1'));
    await tester.tap(navTab('設定'));
    await tester.pumpAndSettle();
    for (final label in [
      '個人資料',
      '通知',
      '行事曆同步',
      '切換為店家',
      '隱私權政策',
      '登出',
      '刪除帳號',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
  });

  group('customer / merchant mode (docs/09 §3.4)', () {
    testWidgets('without a shop, switching opens merchant setup', (
      tester,
    ) async {
      await pumpApp(tester, user: const AuthUser(id: 'u1'));
      await tester.tap(navTab('設定'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings.switchToMerchant')));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, '建立店家'), findsOneWidget);
    });

    testWidgets('with a shop, tabs switch to merchant mode and back', (
      tester,
    ) async {
      final modes = FakeAppModeRepository();
      await pumpApp(
        tester,
        user: const AuthUser(id: 'u1'),
        shops: FakeShopRepository(shop: testShop(published: true)),
        modes: modes,
      );
      await tester.tap(navTab('設定'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings.switchToMerchant')));
      await tester.pumpAndSettle();

      expect(todayAppBar(), findsOneWidget);
      expect(navTab('今日'), findsOneWidget);
      expect(navTab('首頁'), findsNothing);
      expect(modes.stored['u1'], AppMode.merchant);

      await tester.tap(navTab('設定'));
      await tester.pumpAndSettle();
      final settingsList = find
          .descendant(
            of: find.byType(SettingsView),
            matching: find.byType(Scrollable),
          )
          .first;
      for (final label in ['切換為客人', '店家資料', '服務項目', '營業時間', '預約規則', '封鎖名單']) {
        // 設定頁比測試畫面長，先捲動到該項目
        await tester.scrollUntilVisible(
          find.text(label),
          100,
          scrollable: settingsList,
        );
        expect(find.text(label), findsOneWidget, reason: label);
      }

      // 先捲回上方（清單是延遲建立的），再確保整個項目都在畫面內
      await tester.scrollUntilVisible(
        find.byKey(const Key('settings.switchToCustomer')),
        -100,
        scrollable: settingsList,
      );
      await tester.ensureVisible(
        find.byKey(const Key('settings.switchToCustomer')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings.switchToCustomer')));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, '首頁'), findsOneWidget);
      expect(navTab('今日'), findsNothing);
    });

    testWidgets('a remembered merchant mode opens on the today tab', (
      tester,
    ) async {
      final modes = FakeAppModeRepository()..stored['u1'] = AppMode.merchant;
      await pumpApp(
        tester,
        user: const AuthUser(id: 'u1'),
        shops: FakeShopRepository(shop: testShop()),
        modes: modes,
      );
      expect(todayAppBar(), findsOneWidget);
    });
  });
}
