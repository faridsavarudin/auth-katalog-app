import 'package:auth_katalog_app/core/auth/auth_tokens.dart';
import 'package:auth_katalog_app/core/config/app_config.dart';
import 'package:auth_katalog_app/core/error/app_failure.dart';
import 'package:auth_katalog_app/core/network/auth_interceptor.dart';
import 'package:auth_katalog_app/core/network/token_refresher.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_http_adapter.dart';
import '../../support/fixtures.dart';
import '../../support/in_memory_token_storage.dart';

/// The heart of the take-home test: several protected requests hit `401` at the
/// same time, and `POST /auth/refresh` must run **exactly once**.
void main() {
  const expiredToken = 'expired-access-token';
  const freshToken = 'fresh-access-token';

  late FakeHttpAdapter adapter;
  late InMemoryTokenStorage storage;
  late Dio publicDio;
  late Dio authDio;
  late TokenRefresher refresher;
  late int sessionExpiredCalls;

  /// Wires the real production objects (interceptor + refresher) on top of a
  /// fake transport. Nothing under test is stubbed out.
  void buildClient() {
    sessionExpiredCalls = 0;
    adapter = FakeHttpAdapter();

    BaseOptions options() => BaseOptions(baseUrl: AppConfig.baseUrl);

    publicDio = Dio(options())..httpClientAdapter = adapter;
    authDio = Dio(options())..httpClientAdapter = adapter;

    refresher = TokenRefresher(refreshClient: publicDio, storage: storage);

    authDio.interceptors.add(
      AuthInterceptor(
        client: authDio,
        storage: storage,
        refresher: refresher,
        onSessionExpired: () => sessionExpiredCalls++,
      ),
    );
  }

  /// A protected endpoint: `401` for the expired token, `200` for a fresh one.
  FakeResponder protected(Object body) {
    return (RequestOptions options) {
      if (bearerOf(options) == freshToken) {
        return FakeResponse.ok(body);
      }
      return const FakeResponse.unauthorized();
    };
  }

  setUp(() {
    storage = InMemoryTokenStorage(
      initial: const AuthTokens(
        accessToken: expiredToken,
        refreshToken: 'valid-refresh-token',
      ),
    );
    buildClient();
  });

  group('single-flight refresh', () {
    test(
      '3 concurrent 401s refresh once and every request is retried and succeeds',
      () async {
        adapter.onPost(
          '/auth/refresh',
          (_) => const FakeResponse(
            200,
            <String, dynamic>{
              'accessToken': freshToken,
              'refreshToken': 'fresh-refresh-token',
            },
            // Keeps the refresh in flight while the other 401s arrive.
            delay: Duration(milliseconds: 60),
          ),
        );

        adapter.onGet('/auth/me', protected(meResponse()));
        adapter.onGet(
          '/products',
          protected(productsResponse(total: 1, skip: 0, limit: 20)),
        );
        adapter.onGet('/products/1', protected(productJson()));

        final responses =
            await Future.wait<Response<dynamic>>(<Future<Response<dynamic>>>[
              authDio.get<dynamic>('/auth/me'),
              authDio.get<dynamic>('/products'),
              authDio.get<dynamic>('/products/1'),
            ]);

        // 1. The refresh endpoint ran exactly once for the three failures.
        expect(adapter.callCount('POST', '/auth/refresh'), 1);

        // 2. Every original request was retried and ended up successful.
        expect(
          responses.map((Response<dynamic> r) => r.statusCode),
          everyElement(200),
        );
        expect(adapter.callCount('GET', '/auth/me'), 2);
        expect(adapter.callCount('GET', '/products'), 2);
        expect(adapter.callCount('GET', '/products/1'), 2);

        // 3. Each retry carried the new token, never the expired one.
        for (final String path in <String>[
          '/auth/me',
          '/products',
          '/products/1',
        ]) {
          final attempts = adapter.requestsFor('GET', path);
          expect(attempts, hasLength(2));
          expect(attempts.first.bearer, expiredToken);
          expect(attempts.last.bearer, freshToken);
        }

        // 4. The new tokens were persisted once, and nobody was logged out.
        expect(
          await storage.read(),
          const AuthTokens(
            accessToken: freshToken,
            refreshToken: 'fresh-refresh-token',
          ),
        );
        expect(storage.writeCount, 1);
        expect(sessionExpiredCalls, 0);
      },
    );

    test(
      'a 401 arriving after the refresh finished does not refresh again',
      () async {
        adapter.onPost(
          '/auth/refresh',
          (_) => const FakeResponse(200, <String, dynamic>{
            'accessToken': freshToken,
            'refreshToken': 'fresh-refresh-token',
          }),
        );
        adapter.onGet('/auth/me', protected(meResponse()));

        // First call refreshes.
        await authDio.get<dynamic>('/auth/me');
        expect(adapter.callCount('POST', '/auth/refresh'), 1);

        // A late request still carrying the old token: the refresher notices the
        // stored token already changed and short-circuits instead of refreshing.
        final tokens = await refresher.refresh(staleAccessToken: expiredToken);

        expect(tokens.accessToken, freshToken);
        expect(adapter.callCount('POST', '/auth/refresh'), 1);
      },
    );

    test('10 parallel refresh() callers share one network call', () async {
      adapter.onPost(
        '/auth/refresh',
        (_) => const FakeResponse(200, <String, dynamic>{
          'accessToken': freshToken,
          'refreshToken': 'fresh-refresh-token',
        }, delay: Duration(milliseconds: 30)),
      );

      final results = await Future.wait<AuthTokens>(<Future<AuthTokens>>[
        for (int i = 0; i < 10; i++) refresher.refresh(),
      ]);

      expect(adapter.callCount('POST', '/auth/refresh'), 1);
      expect(
        results.every((AuthTokens t) => t.accessToken == freshToken),
        isTrue,
      );
      expect(refresher.isRefreshing, isFalse);
    });
  });

  group('refresh failure', () {
    test(
      'a rejected refresh token clears storage and signals a logout once',
      () async {
        adapter.onPost(
          '/auth/refresh',
          (_) => const FakeResponse(403, <String, dynamic>{
            'message': 'Invalid refresh token',
          }, delay: Duration(milliseconds: 40)),
        );
        adapter.onGet('/auth/me', protected(meResponse()));
        adapter.onGet(
          '/products',
          protected(productsResponse(total: 1, skip: 0, limit: 20)),
        );

        await expectLater(
          Future.wait<Response<dynamic>>(<Future<Response<dynamic>>>[
            authDio.get<dynamic>('/auth/me'),
            authDio.get<dynamic>('/products'),
          ]),
          throwsA(isA<DioException>()),
        );

        expect(adapter.callCount('POST', '/auth/refresh'), 1);
        expect(await storage.read(), isNull);
        expect(storage.clearCount, greaterThanOrEqualTo(1));
        expect(sessionExpiredCalls, greaterThanOrEqualTo(1));
      },
    );

    test('a transient refresh failure keeps the session intact', () async {
      adapter.onPost(
        '/auth/refresh',
        (_) => const FakeResponse(500, <String, dynamic>{
          'message': 'Internal server error',
        }),
      );
      adapter.onGet('/auth/me', protected(meResponse()));

      await expectLater(
        authDio.get<dynamic>('/auth/me'),
        throwsA(isA<DioException>()),
      );

      // A flaky server must not log the user out.
      expect(await storage.read(), isNotNull);
      expect(storage.clearCount, 0);
      expect(sessionExpiredCalls, 0);
    });

    test('a retried request that still fails is not refreshed twice', () async {
      adapter.onPost(
        '/auth/refresh',
        (_) => const FakeResponse(200, <String, dynamic>{
          'accessToken': 'still-rejected-token',
          'refreshToken': 'fresh-refresh-token',
        }),
      );
      // Always 401, whatever the token is.
      adapter.onGet('/auth/me', (_) => const FakeResponse.unauthorized());

      await expectLater(
        authDio.get<dynamic>('/auth/me'),
        throwsA(isA<DioException>()),
      );

      expect(adapter.callCount('POST', '/auth/refresh'), 1);
      expect(adapter.callCount('GET', '/auth/me'), 2);
    });
  });

  group('request decoration', () {
    test('the access token is attached to protected requests', () async {
      adapter.onGet('/auth/me', (_) => FakeResponse.ok(meResponse()));

      await authDio.get<dynamic>('/auth/me');

      expect(adapter.requests.single.bearer, expiredToken);
    });

    test('no Authorization header is sent when there is no session', () async {
      storage = InMemoryTokenStorage();
      buildClient();
      adapter.onGet('/auth/me', (_) => FakeResponse.ok(meResponse()));

      await authDio.get<dynamic>('/auth/me');

      expect(adapter.requests.single.hasAuthorizationHeader, isFalse);
    });

    test(
      'refresh without a stored session reports SessionExpiredException',
      () async {
        storage = InMemoryTokenStorage();
        buildClient();

        await expectLater(
          refresher.refresh(),
          throwsA(isA<SessionExpiredException>()),
        );
        expect(adapter.callCount('POST', '/auth/refresh'), 0);
      },
    );
  });
}
