import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';

/// Builds a bare Dio instance. Interceptors are added by the DI layer so that
/// the "public" client (login/refresh) and the "authenticated" client stay two
/// clearly separate objects.
Dio createDio() {
  final dio = Dio(
    BaseOptions(
      baseUrl: AppConfig.baseUrl,
      connectTimeout: AppConfig.connectTimeout,
      receiveTimeout: AppConfig.receiveTimeout,
      contentType: Headers.jsonContentType,
      responseType: ResponseType.json,
    ),
  );

  if (kDebugMode) {
    dio.interceptors.add(_RedactedLogInterceptor());
  }

  return dio;
}

/// Minimal request/response logger that never prints a JWT.
///
/// `debugPrint` is used rather than `dart:developer`'s `log`: the latter only
/// reaches DevTools, while this trace is meant to be readable straight from
/// `flutter run` / `adb logcat` — it is the evidence that a `401` is followed
/// by exactly one `/auth/refresh` and a replay of the original request.
/// `debugPrint` is a no-op in release builds.
class _RedactedLogInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final hasAuth = options.headers.containsKey('Authorization');
    debugPrint(
      '[http] --> ${options.method} ${options.uri.path}'
      '${hasAuth ? ' (bearer ${_fingerprint(options)})' : ''}',
    );
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    debugPrint(
      '[http] <-- ${response.statusCode} ${response.requestOptions.uri.path}',
    );
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    debugPrint(
      '[http] <-- ${err.response?.statusCode ?? err.type.name} '
      '${err.requestOptions.uri.path}',
    );
    handler.next(err);
  }
}

/// Short, non-reversible marker for the token a request carries, so the log can
/// show that a replay used a *different* token without ever printing the JWT.
String _fingerprint(RequestOptions options) {
  final header = options.headers['Authorization'];
  if (header is! String || header.length < 8) {
    return '????';
  }
  return header.substring(header.length - 6);
}
