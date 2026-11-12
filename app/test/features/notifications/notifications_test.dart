import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/domain/auth_user.dart';
import 'package:anybooking/features/notifications/data/notification_repository.dart';
import 'package:anybooking/features/notifications/ui/notification_center/notifications_view_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_notification_repository.dart';

void main() {
  late FakeNotificationRepository repository;
  late ProviderContainer container;

  void start(List<int> unreadIds, {int total = 3}) {
    repository = FakeNotificationRepository([
      for (var i = 1; i <= total; i++)
        testNotification(
          i,
          readAt: unreadIds.contains(i) ? null : DateTime.utc(2026),
        ),
    ]);
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(signedInAs: const AuthUser(id: 'u1')),
        ),
        notificationRepositoryProvider.overrideWithValue(repository),
      ],
      retry: (_, _) => null,
    );
    container.listen(notificationsViewModelProvider, (_, _) {});
    container.listen(unreadNotificationCountProvider, (_, _) {});
  }

  tearDown(() => container.dispose());

  Future<NotificationsState> load() =>
      container.read(notificationsViewModelProvider.future);
  NotificationsViewModel viewModel() =>
      container.read(notificationsViewModelProvider.notifier);
  Future<int> unread() =>
      container.read(unreadNotificationCountProvider.future);

  test('lists notifications newest first', () async {
    start([2]);
    final state = await load();
    expect(state.items.map((n) => n.id), [3, 2, 1]);
    expect(state.hasMore, isFalse);
    expect(state.hasUnread, isTrue);
    expect(await unread(), 1);
  });

  test('loads the next page', () async {
    start([], total: notificationPageSize + 5);
    var state = await load();
    expect(state.items, hasLength(notificationPageSize));
    expect(state.hasMore, isTrue);

    await viewModel().loadMore();
    state = container.read(notificationsViewModelProvider).value!;
    expect(state.items, hasLength(notificationPageSize + 5));
    expect(state.items.last.id, 1);
    expect(state.hasMore, isFalse);
    expect(repository.calls.last, 'fetchPage 6');
  });

  test('mark all read clears unread and the badge', () async {
    start([1, 3]);
    await load();
    expect(await unread(), 2);

    await viewModel().markAllRead();
    final state = container.read(notificationsViewModelProvider).value!;
    expect(state.hasUnread, isFalse);
    expect(repository.calls.last, 'markRead []');
    expect(await unread(), 0);
  });

  test(
    'opening an unread notification marks it read and returns its route',
    () async {
      start([3]);
      final first = (await load()).items.first;
      expect(await viewModel().open(first), '/bookings/b1');
      expect(repository.calls.last, 'markRead [3]');
      expect(
        container.read(notificationsViewModelProvider).value!.hasUnread,
        isFalse,
      );
      expect(await unread(), 0);
    },
  );

  test('opening a read notification does not call the server', () async {
    start([]);
    final first = (await load()).items.first;
    await viewModel().open(first);
    expect(repository.calls.where((c) => c.startsWith('markRead')), isEmpty);
  });

  test('a failed mark-read still navigates', () async {
    start([3]);
    final first = (await load()).items.first;
    repository.nextError = const AppException(AppErrorCode.network);
    expect(await viewModel().open(first), '/bookings/b1');
  });

  test('a new notification reloads the list and the badge', () async {
    start([]);
    await load();
    repository.items.add(testNotification(9));
    repository.changes.add(null);
    await Future<void>.delayed(Duration.zero);
    expect((await load()).items.first.id, 9);
    expect(await unread(), 1);
  });
}
