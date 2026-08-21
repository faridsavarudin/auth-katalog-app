import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/auth/secure_token_storage.dart';
import '../core/auth/token_storage.dart';
import '../core/network/auth_interceptor.dart';
import '../core/network/dio_factory.dart';
import '../core/network/token_refresher.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/catalog/data/product_repository.dart';

/// Infrastructure wiring.
///
/// Every provider here is overridable, which is what lets the tests swap the
/// secure storage for an in-memory fake and the HTTP adapter for a fake one.

final tokenStorageProvider = Provider<TokenStorage>(
  (ref) => SecureTokenStorage(),
);

/// Client without the auth interceptor: `/auth/login` and `/auth/refresh`.
/// Using it for the refresh call is what prevents an infinite refresh loop.
final publicDioProvider = Provider<Dio>((ref) {
  final dio = createDio();
  ref.onDispose(dio.close);
  return dio;
});

final tokenRefresherProvider = Provider<TokenRefresher>((ref) {
  return TokenRefresher(
    refreshClient: ref.watch(publicDioProvider),
    storage: ref.watch(tokenStorageProvider),
  );
});

/// Client used by every protected call. It owns the [AuthInterceptor], so any
/// `401` raised on it is transparently recovered from.
final authenticatedDioProvider = Provider<Dio>((ref) {
  final dio = createDio();

  // Inserted at index 0 on purpose: `createDio` already registered the debug
  // logger, and interceptors run in registration order. The auth interceptor
  // has to attach the token *before* the logger reports the request.
  dio.interceptors.insert(
    0,
    AuthInterceptor(
      client: dio,
      storage: ref.watch(tokenStorageProvider),
      refresher: ref.watch(tokenRefresherProvider),
      // `ref.read` is lazy on purpose: reading the auth controller eagerly here
      // would create a dependency cycle at construction time.
      onSessionExpired: () =>
          ref.read(authControllerProvider.notifier).onSessionExpired(),
    ),
  );

  ref.onDispose(dio.close);
  return dio;
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    publicClient: ref.watch(publicDioProvider),
    authenticatedClient: ref.watch(authenticatedDioProvider),
    storage: ref.watch(tokenStorageProvider),
  );
});

final productRepositoryProvider = Provider<ProductRepository>((ref) {
  return ProductRepository(client: ref.watch(authenticatedDioProvider));
});
