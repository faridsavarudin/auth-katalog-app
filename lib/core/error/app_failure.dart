/// Domain-level error type.
///
/// Nothing above the data layer is allowed to know about `DioException`:
/// repositories translate transport errors into one of these sealed cases so
/// that the presentation layer can pattern-match on them exhaustively.
sealed class AppFailure implements Exception {
  const AppFailure(this.message);

  final String message;

  @override
  String toString() => '$runtimeType($message)';
}

/// The device could not reach the server at all (airplane mode, DNS, timeout).
final class NetworkFailure extends AppFailure {
  const NetworkFailure([super.message = 'Tidak ada koneksi internet.']);
}

/// The server answered, but with an error status code.
final class ServerFailure extends AppFailure {
  const ServerFailure(super.message, {this.statusCode});

  final int? statusCode;
}

/// Credentials rejected by `POST /auth/login`.
final class InvalidCredentialsFailure extends AppFailure {
  const InvalidCredentialsFailure([
    super.message = 'Username atau password salah.',
  ]);
}

/// The refresh token is gone or no longer accepted: the user must log in again.
final class SessionExpiredFailure extends AppFailure {
  const SessionExpiredFailure([
    super.message = 'Sesi kamu berakhir. Silakan login lagi.',
  ]);
}

/// Anything we could not classify (parsing bugs, unexpected payloads).
final class UnknownFailure extends AppFailure {
  const UnknownFailure([super.message = 'Terjadi kesalahan tak terduga.']);
}

/// Thrown by the refresh coordinator and caught by the auth interceptor.
///
/// It is deliberately *not* an [AppFailure] subtype used by repositories: it is
/// the internal signal that means "stop retrying, wipe the session".
final class SessionExpiredException implements Exception {
  const SessionExpiredException([this.reason = 'Refresh token rejected']);

  final String reason;

  @override
  String toString() => 'SessionExpiredException($reason)';
}
