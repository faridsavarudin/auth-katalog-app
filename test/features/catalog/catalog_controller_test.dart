import 'package:auth_katalog_app/core/config/app_config.dart';
import 'package:auth_katalog_app/core/error/app_failure.dart';
import 'package:auth_katalog_app/di/providers.dart';
import 'package:auth_katalog_app/features/catalog/presentation/catalog_controller.dart';
import 'package:auth_katalog_app/features/catalog/presentation/catalog_state.dart';
import 'package:auth_katalog_app/features/catalog/presentation/search_query_controller.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_http_adapter.dart';
import '../../support/fixtures.dart';

void main() {
  late FakeHttpAdapter adapter;
  late ProviderContainer container;

  setUp(() {
    adapter = FakeHttpAdapter();

    final dio = Dio(BaseOptions(baseUrl: AppConfig.baseUrl))
      ..httpClientAdapter = adapter;

    container = ProviderContainer(
      overrides: [authenticatedDioProvider.overrideWithValue(dio)],
      // Riverpod 3 retries failing providers automatically; tests must see the
      // failure exactly once.
      retry: (int retryCount, Object error) => null,
    );
    addTearDown(container.dispose);
  });

  /// Auto-disposed providers are torn down as soon as nothing listens to them,
  /// which would make every `read` rebuild from scratch. One dummy listener
  /// keeps the controller alive for the whole test, exactly like a mounted
  /// widget would.
  void keepAlive() {
    container.listen<AsyncValue<CatalogState>>(
      catalogControllerProvider,
      (AsyncValue<CatalogState>? _, AsyncValue<CatalogState> __) {},
    );
  }

  test('the first page is loaded from GET /products', () async {
    adapter.onGet(
      '/products',
      (RequestOptions options) => FakeResponse.ok(
        productsResponse(
          total: 50,
          skip: int.parse(options.queryParameters['skip'].toString()),
          limit: AppConfig.pageSize,
        ),
      ),
    );

    keepAlive();
    final state = await container.read(catalogControllerProvider.future);

    expect(state.items, hasLength(AppConfig.pageSize));
    expect(state.total, 50);
    expect(state.hasMore, isTrue);
    expect(state.isEmpty, isFalse);
  });

  test('loadMore appends the next page and stops at the end', () async {
    adapter.onGet(
      '/products',
      (RequestOptions options) => FakeResponse.ok(
        productsResponse(
          total: 30,
          skip: int.parse(options.queryParameters['skip'].toString()),
          limit: AppConfig.pageSize,
        ),
      ),
    );

    keepAlive();
    await container.read(catalogControllerProvider.future);
    final controller = container.read(catalogControllerProvider.notifier);

    await controller.loadMore();

    final state = container.read(catalogControllerProvider).requireValue;
    expect(state.items, hasLength(30));
    expect(state.hasMore, isFalse);
    expect(state.isLoadingMore, isFalse);

    // Nothing left to fetch: a further call must not hit the network again.
    await controller.loadMore();
    expect(adapter.callCount('GET', '/products'), 2);
  });

  test(
    'a failing loadMore keeps the visible list and exposes the error',
    () async {
      var call = 0;
      adapter.onGet('/products', (RequestOptions options) {
        call++;
        if (call == 1) {
          return FakeResponse.ok(
            productsResponse(total: 60, skip: 0, limit: AppConfig.pageSize),
          );
        }
        return const FakeResponse(500, <String, dynamic>{'message': 'boom'});
      });

      keepAlive();
      await container.read(catalogControllerProvider.future);
      await container.read(catalogControllerProvider.notifier).loadMore();

      final state = container.read(catalogControllerProvider).requireValue;
      expect(state.items, hasLength(AppConfig.pageSize));
      expect(state.isLoadingMore, isFalse);
      expect(state.loadMoreFailure, isA<ServerFailure>());
    },
  );

  test('a settled search term switches to GET /products/search', () async {
    adapter.onGet(
      '/products',
      (_) => FakeResponse.ok(
        productsResponse(total: 40, skip: 0, limit: AppConfig.pageSize),
      ),
    );
    adapter.onGet(
      '/products/search',
      (_) => FakeResponse.ok(
        productsResponse(
          total: 1,
          skip: 0,
          limit: AppConfig.pageSize,
          count: 1,
        ),
      ),
    );

    keepAlive();
    await container.read(catalogControllerProvider.future);

    // Waits for the debounce to elapse, like a real keystroke would.
    container.read(searchQueryProvider.notifier).onChanged('phone');
    await Future<void>.delayed(
      AppConfig.searchDebounce + const Duration(milliseconds: 120),
    );

    final state = await container.read(catalogControllerProvider.future);

    expect(container.read(searchQueryProvider), 'phone');
    expect(adapter.callCount('GET', '/products/search'), 1);
    expect(state.query, 'phone');
    expect(state.items, hasLength(1));
    expect(
      adapter
          .requestsFor('GET', '/products/search')
          .single
          .uri
          .queryParameters['q'],
      'phone',
    );
  });

  test('an empty search result produces an empty (not error) state', () async {
    adapter.onGet(
      '/products',
      (_) => FakeResponse.ok(
        productsResponse(total: 40, skip: 0, limit: AppConfig.pageSize),
      ),
    );
    adapter.onGet(
      '/products/search',
      (_) => FakeResponse.ok(
        productsResponse(
          total: 0,
          skip: 0,
          limit: AppConfig.pageSize,
          count: 0,
        ),
      ),
    );

    keepAlive();
    await container.read(catalogControllerProvider.future);
    container.read(searchQueryProvider.notifier).onChanged('zzzzz');
    await Future<void>.delayed(
      AppConfig.searchDebounce + const Duration(milliseconds: 120),
    );

    final state = await container.read(catalogControllerProvider.future);

    expect(state.isEmpty, isTrue);
    expect(state.isSearching, isTrue);
    expect(state.hasMore, isFalse);
  });

  test(
    'a failing first page ends in an error state, not an empty list',
    () async {
      adapter.onGet(
        '/products',
        (_) => const FakeResponse(500, <String, dynamic>{'message': 'boom'}),
      );

      await expectLater(
        container.read(catalogControllerProvider.future),
        throwsA(isA<ServerFailure>()),
      );
    },
  );

  group('search debounce', () {
    test('only the settled keystroke reaches the state', () async {
      final container = ProviderContainer(
        retry: (int retryCount, Object error) => null,
      );
      addTearDown(container.dispose);

      final List<String> emitted = <String>[];
      // Listen *before* touching the notifier: the subscription is what keeps
      // the auto-disposed controller (and its debounce timer) alive.
      container.listen<String>(
        searchQueryProvider,
        (String? _, String next) => emitted.add(next),
      );
      final notifier = container.read(searchQueryProvider.notifier);

      notifier
        ..onChanged('p')
        ..onChanged('ph')
        ..onChanged('pho');

      // Still inside the debounce window: nothing emitted yet.
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(emitted, isEmpty);
      expect(container.read(searchQueryProvider), '');

      await Future<void>.delayed(
        AppConfig.searchDebounce + const Duration(milliseconds: 120),
      );

      expect(emitted, <String>['pho']);
    });
  });
}
