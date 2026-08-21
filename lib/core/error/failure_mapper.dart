import 'dart:io';

import 'package:dio/dio.dart';

import 'app_failure.dart';

/// Translates transport-level errors into [AppFailure].
///
/// This is the single place where `dio` knowledge stops. Keeping it in one
/// function also makes the "no internet vs server error" distinction testable.
AppFailure mapDioException(DioException error) {
  if (error.error is SessionExpiredException) {
    return const SessionExpiredFailure();
  }

  switch (error.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.transformTimeout:
      return const NetworkFailure('Koneksi timeout. Coba lagi.');
    case DioExceptionType.connectionError:
      return const NetworkFailure();
    case DioExceptionType.cancel:
      return const UnknownFailure('Permintaan dibatalkan.');
    case DioExceptionType.badCertificate:
      return const NetworkFailure('Sertifikat server tidak valid.');
    case DioExceptionType.unknown:
      if (error.error is SocketException) {
        return const NetworkFailure();
      }
      return UnknownFailure(error.message ?? 'Terjadi kesalahan tak terduga.');
    case DioExceptionType.badResponse:
      return _mapBadResponse(error.response);
  }
}

AppFailure _mapBadResponse(Response<dynamic>? response) {
  final statusCode = response?.statusCode;
  final serverMessage = _extractMessage(response?.data);

  return switch (statusCode) {
    400 || 401 when _looksLikeCredentialError(serverMessage) =>
      InvalidCredentialsFailure(
        serverMessage ?? 'Username atau password salah.',
      ),
    401 || 403 => SessionExpiredFailure(
      serverMessage ?? 'Sesi kamu berakhir. Silakan login lagi.',
    ),
    404 => ServerFailure(
      serverMessage ?? 'Data tidak ditemukan.',
      statusCode: statusCode,
    ),
    _ => ServerFailure(
      serverMessage ?? 'Server sedang bermasalah (${statusCode ?? '-'}).',
      statusCode: statusCode,
    ),
  };
}

bool _looksLikeCredentialError(String? message) {
  if (message == null) {
    return false;
  }
  final lower = message.toLowerCase();
  return lower.contains('credential') || lower.contains('username');
}

/// dummyjson reports errors as `{"message": "..."}`.
String? _extractMessage(Object? data) {
  if (data is Map && data['message'] is String) {
    return data['message'] as String;
  }
  return null;
}

/// Convenience for the presentation layer: turns *any* thrown object into a
/// user-facing message so a screen can never render a raw stack trace.
AppFailure asAppFailure(Object error) => switch (error) {
  final AppFailure failure => failure,
  final DioException dioError => mapDioException(dioError),
  SessionExpiredException() => const SessionExpiredFailure(),
  SocketException() => const NetworkFailure(),
  _ => const UnknownFailure(),
};

/// Runs [body] and guarantees that only [AppFailure] escapes the data layer.
Future<T> guardFailure<T>(Future<T> Function() body) async {
  try {
    return await body();
  } on AppFailure {
    rethrow;
  } on DioException catch (error) {
    throw mapDioException(error);
  } catch (error) {
    throw asAppFailure(error);
  }
}
