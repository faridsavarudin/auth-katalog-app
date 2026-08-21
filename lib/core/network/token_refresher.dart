import 'dart:async';

import 'package:dio/dio.dart';

import '../auth/auth_tokens.dart';
import '../auth/token_storage.dart';
import '../config/app_config.dart';
import '../error/app_failure.dart';

/// Coordinates `POST /auth/refresh` so that it can never run more than once at
/// a time — the "single-flight" requirement of the test.
///
/// How it works:
///
/// 1. The first caller finds `_inFlight == null`, publishes its own future into
///    `_inFlight` **synchronously** (before any `await`), and starts the real
///    network call. Because Dart is single-threaded and the publication happens
///    before the first suspension point, no other caller can slip in between
///    the check and the assignment.
/// 2. Every caller that arrives while the request is running gets that exact
///    same future back and simply awaits it. They issue no HTTP call at all.
/// 3. When the call settles, `_inFlight` is cleared and every waiter is
///    completed with the same tokens (or the same error).
/// 4. A caller that arrives *just after* a refresh finished passes the access
///    token its failed request had used ([staleAccessToken]). If storage now
///    holds a different token, the session was already renewed by someone else,
///    so we return the stored tokens without touching the network. This closes
///    the last race window: N concurrent 401s produce exactly one refresh call
///    even if some of the error handlers run after the refresh completed.
class TokenRefresher {
  TokenRefresher({required Dio refreshClient, required TokenStorage storage})
    : _client = refreshClient,
      _storage = storage;

  /// A Dio instance **without** the auth interceptor, otherwise a failing
  /// refresh would recursively trigger another refresh.
  final Dio _client;
  final TokenStorage _storage;

  Future<AuthTokens>? _inFlight;

  /// Visible for tests / debugging.
  bool get isRefreshing => _inFlight != null;

  /// Returns valid tokens, refreshing at most once for all concurrent callers.
  ///
  /// Throws [SessionExpiredException] when the refresh token is rejected, and
  /// rethrows the original [DioException] for transient failures (no internet,
  /// 5xx) so a flaky network does not log the user out.
  Future<AuthTokens> refresh({String? staleAccessToken}) {
    final inFlight = _inFlight;
    if (inFlight != null) {
      return inFlight;
    }

    final completer = Completer<AuthTokens>();
    _inFlight = completer.future;

    _performRefresh(staleAccessToken).then(
      (tokens) {
        _inFlight = null;
        completer.complete(tokens);
      },
      onError: (Object error, StackTrace stackTrace) {
        _inFlight = null;
        completer.completeError(error, stackTrace);
      },
    );

    return completer.future;
  }

  Future<AuthTokens> _performRefresh(String? staleAccessToken) async {
    final stored = await _storage.read();
    if (stored == null) {
      throw const SessionExpiredException('No session stored');
    }

    if (staleAccessToken != null && stored.accessToken != staleAccessToken) {
      // Someone else already rotated the tokens while this request was flying.
      return stored;
    }

    try {
      final response = await _client.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: <String, dynamic>{
          'refreshToken': stored.refreshToken,
          'expiresInMins': AppConfig.tokenExpiresInMinutes,
        },
      );

      final data = response.data;
      if (data == null) {
        throw const SessionExpiredException('Empty refresh response');
      }

      final tokens = AuthTokens.fromJson(data);
      await _storage.write(tokens);
      return tokens;
    } on DioException catch (error) {
      final statusCode = error.response?.statusCode;
      if (statusCode == 400 || statusCode == 401 || statusCode == 403) {
        throw SessionExpiredException('Refresh rejected with $statusCode');
      }
      // Transient problem: keep the session, let the caller surface the error.
      rethrow;
    } on FormatException catch (error) {
      throw SessionExpiredException('Malformed refresh response: $error');
    }
  }
}
