import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../auth/token_storage.dart';
import '../error/app_failure.dart';
import 'token_refresher.dart';

/// Signature invoked when the session can no longer be recovered.
typedef SessionExpiredCallback = void Function();

/// Adds `Authorization: Bearer <accessToken>` to protected requests and
/// transparently recovers from `401` responses.
///
/// A plain [Interceptor] is used on purpose instead of [QueuedInterceptor]:
/// a queued interceptor serialises *every* request through the interceptor,
/// which would hide the concurrency problem rather than solve it (and would
/// destroy request parallelism for the whole app). Concurrency is handled where
/// it belongs — inside [TokenRefresher].
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required Dio client,
    required TokenStorage storage,
    required TokenRefresher refresher,
    required SessionExpiredCallback onSessionExpired,
  }) : _client = client,
       _storage = storage,
       _refresher = refresher,
       _onSessionExpired = onSessionExpired;

  /// The very Dio instance this interceptor is attached to; used to replay the
  /// original request through the full pipeline after a successful refresh.
  final Dio _client;
  final TokenStorage _storage;
  final TokenRefresher _refresher;
  final SessionExpiredCallback _onSessionExpired;

  static const String _retriedKey = 'auth_interceptor.retried';
  static const String authorizationHeader = 'Authorization';

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final tokens = await _storage.read();
    if (tokens != null) {
      options.headers[authorizationHeader] = 'Bearer ${tokens.accessToken}';
    }
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    if (!_shouldTryRefresh(err)) {
      handler.next(err);
      return;
    }

    final staleAccessToken = _bearerValue(
      err.requestOptions.headers[authorizationHeader],
    );

    _trace('401 on ${err.requestOptions.path} -> refreshing (single-flight)');

    try {
      final tokens = await _refresher.refresh(
        staleAccessToken: staleAccessToken,
      );

      final retryOptions = err.requestOptions
        ..extra[_retriedKey] = true
        ..headers[authorizationHeader] = 'Bearer ${tokens.accessToken}';

      _trace('replaying ${err.requestOptions.path} with the refreshed token');
      final response = await _client.fetch<dynamic>(retryOptions);
      handler.resolve(response);
    } on SessionExpiredException catch (error) {
      // The refresh token itself is dead: wipe everything and bounce the user
      // back to the login screen.
      _trace('refresh rejected -> clearing session');
      await _storage.clear();
      _onSessionExpired();
      handler.reject(
        DioException(
          requestOptions: err.requestOptions,
          response: err.response,
          type: DioExceptionType.badResponse,
          error: error,
          message: 'Session expired',
        ),
      );
    } on DioException catch (error) {
      handler.next(error);
    } catch (error, stackTrace) {
      handler.next(
        DioException(
          requestOptions: err.requestOptions,
          error: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  bool _shouldTryRefresh(DioException err) {
    if (err.response?.statusCode != 401) {
      return false;
    }
    // Never refresh twice for the same request: if the replay is rejected as
    // well, the failure is real and must reach the caller.
    if (err.requestOptions.extra[_retriedKey] == true) {
      return false;
    }
    return true;
  }

  /// Debug-only trace so the silent recovery is observable from
  /// `flutter run` / `adb logcat` without a debugger attached.
  void _trace(String message) {
    if (kDebugMode) {
      debugPrint('[auth] $message');
    }
  }

  String? _bearerValue(Object? header) {
    if (header is! String) {
      return null;
    }
    const prefix = 'Bearer ';
    return header.startsWith(prefix) ? header.substring(prefix.length) : header;
  }
}
