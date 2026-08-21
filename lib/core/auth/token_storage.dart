import 'auth_tokens.dart';

/// Persistence contract for the session tokens.
///
/// The interceptor and the refresher depend on this abstraction rather than on
/// `flutter_secure_storage`, which is what makes the single-flight test able to
/// run on the Dart VM without any platform channel.
abstract interface class TokenStorage {
  Future<AuthTokens?> read();

  Future<void> write(AuthTokens tokens);

  Future<void> clear();
}
