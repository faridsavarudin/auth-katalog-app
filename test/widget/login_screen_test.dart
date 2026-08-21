import 'package:auth_katalog_app/core/config/app_config.dart';
import 'package:auth_katalog_app/di/providers.dart';
import 'package:auth_katalog_app/features/auth/presentation/auth_controller.dart';
import 'package:auth_katalog_app/features/auth/presentation/login_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_http_adapter.dart';
import '../support/fixtures.dart';
import '../support/in_memory_token_storage.dart';

void main() {
  late FakeHttpAdapter adapter;
  late InMemoryTokenStorage storage;

  Future<void> pumpLoginScreen(WidgetTester tester) async {
    final dio = Dio(BaseOptions(baseUrl: AppConfig.baseUrl))
      ..httpClientAdapter = adapter;

    await tester.pumpWidget(
      ProviderScope(
        retry: (int retryCount, Object error) => null,
        overrides: [
          publicDioProvider.overrideWithValue(dio),
          authenticatedDioProvider.overrideWithValue(dio),
          tokenStorageProvider.overrideWithValue(storage),
        ],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
  }

  setUp(() {
    adapter = FakeHttpAdapter();
    storage = InMemoryTokenStorage();
  });

  testWidgets('empty fields are rejected before any request is sent', (
    WidgetTester tester,
  ) async {
    await pumpLoginScreen(tester);

    await tester.tap(find.byKey(const Key('login_submit_button')));
    await tester.pumpAndSettle();

    expect(find.text('Username wajib diisi'), findsOneWidget);
    expect(find.text('Password wajib diisi'), findsOneWidget);
    expect(adapter.requests, isEmpty);
  });

  testWidgets('a rejected login shows a readable error, not a blank screen', (
    WidgetTester tester,
  ) async {
    adapter.onPost(
      '/auth/login',
      (_) => const FakeResponse(400, <String, dynamic>{
        'message': 'Invalid credentials',
      }),
    );

    await pumpLoginScreen(tester);

    await tester.enterText(
      find.byKey(const Key('login_username_field')),
      'emilys',
    );
    await tester.enterText(
      find.byKey(const Key('login_password_field')),
      'wrong-password',
    );
    await tester.tap(find.byKey(const Key('login_submit_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('login_error_banner')), findsOneWidget);
    expect(find.textContaining('Invalid credentials'), findsOneWidget);
  });

  testWidgets('a successful login stores the tokens and flips the session', (
    WidgetTester tester,
  ) async {
    adapter.onPost('/auth/login', (_) => FakeResponse.ok(loginResponse()));

    late ProviderContainer container;
    final dio = Dio(BaseOptions(baseUrl: AppConfig.baseUrl))
      ..httpClientAdapter = adapter;

    await tester.pumpWidget(
      ProviderScope(
        retry: (int retryCount, Object error) => null,
        overrides: [
          publicDioProvider.overrideWithValue(dio),
          authenticatedDioProvider.overrideWithValue(dio),
          tokenStorageProvider.overrideWithValue(storage),
        ],
        child: Builder(
          builder: (BuildContext context) {
            container = ProviderScope.containerOf(context);
            return const MaterialApp(home: LoginScreen());
          },
        ),
      ),
    );

    await tester.enterText(
      find.byKey(const Key('login_username_field')),
      'emilys',
    );
    await tester.enterText(
      find.byKey(const Key('login_password_field')),
      'emilyspass',
    );
    await tester.tap(find.byKey(const Key('login_submit_button')));
    await tester.pumpAndSettle();

    expect(await storage.read(), isNotNull);
    expect(
      container.read(authControllerProvider).value,
      AuthStatus.authenticated,
    );
    expect(find.byKey(const Key('login_error_banner')), findsNothing);
  });
}
