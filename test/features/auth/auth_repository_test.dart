import 'dart:io';

import 'package:auth_katalog_app/core/auth/auth_tokens.dart';
import 'package:auth_katalog_app/core/config/app_config.dart';
import 'package:auth_katalog_app/core/error/app_failure.dart';
import 'package:auth_katalog_app/features/auth/data/auth_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_http_adapter.dart';
import '../../support/fixtures.dart';
import '../../support/in_memory_token_storage.dart';

void main() {
  late FakeHttpAdapter adapter;
  late InMemoryTokenStorage storage;
  late AuthRepository repository;

  setUp(() {
    adapter = FakeHttpAdapter();
    storage = InMemoryTokenStorage();

    final dio = Dio(BaseOptions(baseUrl: AppConfig.baseUrl))
      ..httpClientAdapter = adapter;

    repository = AuthRepository(
      publicClient: dio,
      authenticatedClient: dio,
      storage: storage,
    );
  });

  test('login persists both tokens and returns the user', () async {
    adapter.onPost('/auth/login', (_) => FakeResponse.ok(loginResponse()));

    final profile = await repository.login(
      username: 'emilys',
      password: 'emilyspass',
    );

    expect(profile.username, 'emilys');
    expect(profile.fullName, 'Emily Johnson');
    expect(
      await storage.read(),
      const AuthTokens(accessToken: 'access-1', refreshToken: 'refresh-1'),
    );
  });

  test('login sends expiresInMins so the refresh flow is exercised', () async {
    adapter.onPost('/auth/login', (_) => FakeResponse.ok(loginResponse()));

    await repository.login(username: 'emilys', password: 'emilyspass');

    final body = adapter.requestsFor('POST', '/auth/login').single.data;
    expect(body, isA<Map<String, dynamic>>());
    expect(
      (body! as Map<String, dynamic>)['expiresInMins'],
      AppConfig.tokenExpiresInMinutes,
    );
  });

  test('wrong credentials surface as InvalidCredentialsFailure', () async {
    adapter.onPost(
      '/auth/login',
      (_) => const FakeResponse(400, <String, dynamic>{
        'message': 'Invalid credentials',
      }),
    );

    await expectLater(
      repository.login(username: 'emilys', password: 'wrong'),
      throwsA(isA<InvalidCredentialsFailure>()),
    );
    expect(await storage.read(), isNull);
  });

  test('a connection problem surfaces as NetworkFailure', () async {
    adapter.onPost(
      '/auth/login',
      (_) => throw SocketException('Failed host lookup'),
    );

    await expectLater(
      repository.login(username: 'emilys', password: 'emilyspass'),
      throwsA(isA<NetworkFailure>()),
    );
  });

  test('a 500 surfaces as ServerFailure, not as a network problem', () async {
    adapter.onPost(
      '/auth/login',
      (_) => const FakeResponse(500, <String, dynamic>{'message': 'boom'}),
    );

    await expectLater(
      repository.login(username: 'emilys', password: 'emilyspass'),
      throwsA(isA<ServerFailure>()),
    );
  });

  test('fetchProfile parses GET /auth/me', () async {
    adapter.onGet('/auth/me', (_) => FakeResponse.ok(meResponse()));

    final profile = await repository.fetchProfile();

    expect(profile.id, 1);
    expect(profile.initials, 'EJ');
  });

  test('logout clears the stored tokens', () async {
    await storage.write(const AuthTokens(accessToken: 'a', refreshToken: 'b'));
    expect(await repository.hasSession(), isTrue);

    await repository.logout();

    expect(await repository.hasSession(), isFalse);
    expect(storage.clearCount, 1);
  });
}
