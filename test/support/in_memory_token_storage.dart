import 'package:auth_katalog_app/core/auth/auth_tokens.dart';
import 'package:auth_katalog_app/core/auth/token_storage.dart';

/// [TokenStorage] fake: no platform channel, so the tests run on the Dart VM.
///
/// It also counts writes and clears, which is how the tests assert that a
/// rejected refresh really wipes the session.
class InMemoryTokenStorage implements TokenStorage {
  InMemoryTokenStorage({AuthTokens? initial}) : _tokens = initial;

  AuthTokens? _tokens;

  int writeCount = 0;
  int clearCount = 0;

  @override
  Future<AuthTokens?> read() async => _tokens;

  @override
  Future<void> write(AuthTokens tokens) async {
    writeCount++;
    _tokens = tokens;
  }

  @override
  Future<void> clear() async {
    clearCount++;
    _tokens = null;
  }
}
