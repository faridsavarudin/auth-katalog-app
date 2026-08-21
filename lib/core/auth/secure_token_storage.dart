import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../config/app_config.dart';
import 'auth_tokens.dart';
import 'token_storage.dart';

/// [TokenStorage] backed by the platform keystore (Keychain on iOS,
/// `EncryptedSharedPreferences`/Keystore on Android).
///
/// SharedPreferences is deliberately not used: it stores plain text that is
/// readable on a rooted device or through a backup.
///
/// A small in-memory cache sits in front of the plugin because the interceptor
/// touches the token on *every* request; without it each call would cross a
/// platform channel. The cache is always written through, never behind, so the
/// keystore stays the source of truth.
class SecureTokenStorage implements TokenStorage {
  SecureTokenStorage({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  AuthTokens? _cached;
  bool _loaded = false;
  Future<AuthTokens?>? _pendingRead;

  @override
  Future<AuthTokens?> read() {
    if (_loaded) {
      return Future<AuthTokens?>.value(_cached);
    }
    // Collapse concurrent cold reads into a single platform-channel round trip.
    return _pendingRead ??= _readFromDisk().whenComplete(() {
      _pendingRead = null;
    });
  }

  Future<AuthTokens?> _readFromDisk() async {
    final accessToken = await _storage.read(key: StorageKeys.accessToken);
    final refreshToken = await _storage.read(key: StorageKeys.refreshToken);

    _cached = (accessToken != null && refreshToken != null)
        ? AuthTokens(accessToken: accessToken, refreshToken: refreshToken)
        : null;
    _loaded = true;
    return _cached;
  }

  @override
  Future<void> write(AuthTokens tokens) async {
    _cached = tokens;
    _loaded = true;
    await _storage.write(
      key: StorageKeys.accessToken,
      value: tokens.accessToken,
    );
    await _storage.write(
      key: StorageKeys.refreshToken,
      value: tokens.refreshToken,
    );
  }

  @override
  Future<void> clear() async {
    _cached = null;
    _loaded = true;
    await _storage.delete(key: StorageKeys.accessToken);
    await _storage.delete(key: StorageKeys.refreshToken);
  }
}
