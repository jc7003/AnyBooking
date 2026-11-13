import 'dart:async';

import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/domain/auth_user.dart';
import 'package:anybooking/features/chat/data/chat_repository.dart';
import 'package:anybooking/features/explore/data/explore_repository.dart';
import 'package:anybooking/features/explore/ui/search/search_view_model.dart';
import 'package:anybooking/features/explore/ui/shop_page/shop_page_view_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_chat_repository.dart';
import '../../helpers/fake_explore_repository.dart';
import '../../helpers/fake_service_repository.dart';
import '../../helpers/fake_shop_repository.dart';

void main() {
  late FakeExploreRepository repository;
  late FakeChatRepository chats;
  late ProviderContainer container;

  setUp(() {
    repository = FakeExploreRepository(
      shops: [
        testShop(published: true),
        testShop().copyWith(id: 'shop-2', name: '小明美甲'),
      ],
      services: [
        testService('b', sortOrder: 2),
        testService('a', sortOrder: 1),
        testService('off', active: false),
      ],
    );
    chats = FakeChatRepository(me: 'u9');
    container = ProviderContainer(
      overrides: [
        exploreRepositoryProvider.overrideWithValue(repository),
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(signedInAs: const AuthUser(id: 'u9')),
        ),
        chatRepositoryProvider.overrideWithValue(chats),
      ],
      retry: (_, _) => null,
    );
  });
  tearDown(() => container.dispose());

  test('escapeLikePattern treats wildcards as text', () {
    expect(escapeLikePattern(r'100%_off\'), r'100\%\_off\\');
    expect(escapeLikePattern('剪髮'), '剪髮');
  });

  group('C02 search', () {
    SearchViewModel viewModel() =>
        container.read(searchViewModelProvider.notifier);
    SearchState state() => container.read(searchViewModelProvider);

    setUp(() => container.listen(searchViewModelProvider, (_, _) {}));

    test('starts without results', () {
      expect(state().results, isNull);
    });

    test('finds published shops only', () async {
      await viewModel().search(' 小明 ');
      expect(repository.searches, ['小明']);
      expect(state().results?.map((s) => s.id), ['shop-1']);
      expect(state().isLoading, isFalse);
    });

    test('a blank query clears the results without searching', () async {
      await viewModel().search('小明');
      await viewModel().search('   ');
      expect(state().results, isNull);
      expect(repository.searches, ['小明']);
    });

    test('an older response does not overwrite a newer one', () async {
      final slow = Completer<void>();
      repository.pendingSearches['小'] = slow;
      final first = viewModel().search('小');
      await viewModel().search('美甲');
      slow.complete();
      await first;
      expect(state().query, '美甲');
      expect(state().results, isEmpty);
    });

    test('failure shows the error', () async {
      repository.nextError = const AppException(AppErrorCode.network);
      await viewModel().search('小明');
      expect(state().error, AppErrorCode.network);
      expect(state().isLoading, isFalse);
    });
  });

  group('C03 shop page', () {
    test('loads the shop and its active services in order', () async {
      final provider = shopPageViewModelProvider('shop-1');
      container.listen(provider, (_, _) {});
      final s = await container.read(provider.future);
      expect(s.shop.name, '小明理髮');
      expect(s.services.map((x) => x.id), ['a', 'b']);
      expect(s.coverUrl, isNull);
    });

    test('「傳訊息」 only when there is a conversation (docs/09 §2)', () async {
      final provider = shopPageViewModelProvider('shop-1');
      container.listen(provider, (_, _) {});
      expect((await container.read(provider.future)).conversationId, isNull);

      chats.conversations = [testConversation('c1', customerId: 'u9')];
      container.invalidate(provider);
      expect((await container.read(provider.future)).conversationId, 'c1');
    });

    test('cover path becomes a public url', () async {
      repository.shops = [
        testShop(published: true).copyWith(coverPath: 'shop-1/1.jpg'),
      ];
      final provider = shopPageViewModelProvider('shop-1');
      container.listen(provider, (_, _) {});
      final s = await container.read(provider.future);
      expect(s.coverUrl, 'https://cdn.test/shop-1/1.jpg');
    });

    test('an unpublished shop is not found', () async {
      final provider = shopPageViewModelProvider('shop-2');
      container.listen(provider, (_, _) {});
      await expectLater(
        container.read(provider.future),
        throwsA(
          isA<AppException>().having(
            (e) => e.code,
            'code',
            AppErrorCode.notFound,
          ),
        ),
      );
    });
  });
}
