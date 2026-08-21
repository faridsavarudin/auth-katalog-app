import 'package:auth_katalog_app/core/auth/auth_tokens.dart';
import 'package:auth_katalog_app/core/auth/secure_token_storage.dart';
import 'package:auth_katalog_app/core/config/app_config.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

/// Stands in for the plugin so the keystore wrapper can be tested on the Dart
/// VM. `implements` plus `noSuchMethod` keeps it to the three methods
/// [SecureTokenStorage] actually calls — anything else is a bug, and throwing
/// says so loudly instead of silently returning null.
class FakeSecureStorage implements FlutterSecureStorage {
  final Map<String, String> values = <String, String>{};

  int readCount = 0;
  int writeCount = 0;
  int deleteCount = 0;

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    readCount++;
    return values[key];
  }

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    writeCount++;
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    deleteCount++;
    values.remove(key);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnsupportedError(
    '${invocation.memberName} is not used by SecureTokenStorage',
  );
}

void main() {
  late FakeSecureStorage plugin;
  late SecureTokenStorage storage;

  const tokens = AuthTokens(accessToken: 'access-1', refreshToken: 'refresh-1');

  setUp(() {
    plugin = FakeSecureStorage();
    storage = SecureTokenStorage(storage: plugin);
  });

  test('reads nothing when the keystore is empty', () async {
    expect(await storage.read(), isNull);
  });

  test('a half-written pair is treated as no session', () async {
    plugin.values[StorageKeys.accessToken] = 'orphan';

    // An access token without a refresh token cannot be recovered from, so it
    // must not be reported as a usable session.
    expect(await storage.read(), isNull);
  });

  test('write persists both keys and read returns them', () async {
    await storage.write(tokens);

    expect(plugin.values[StorageKeys.accessToken], 'access-1');
    expect(plugin.values[StorageKeys.refreshToken], 'refresh-1');
    expect(await storage.read(), tokens);
  });

  test('the cache spares the plugin on every later read', () async {
    await storage.read();
    final readsAfterColdStart = plugin.readCount;

    await storage.read();
    await storage.read();

    // Two keys, one cold round trip, nothing after that. The interceptor
    // touches the token on every request, so this is the hot path.
    expect(readsAfterColdStart, 2);
    expect(plugin.readCount, 2);
  });

  test('concurrent cold reads collapse into one round trip', () async {
    plugin.values[StorageKeys.accessToken] = 'access-1';
    plugin.values[StorageKeys.refreshToken] = 'refresh-1';

    final results = await Future.wait<AuthTokens?>(<Future<AuthTokens?>>[
      storage.read(),
      storage.read(),
      storage.read(),
      storage.read(),
    ]);

    expect(results, everyElement(tokens));
    expect(plugin.readCount, 2);
  });

  test('write is write-through, so a later read sees the new pair', () async {
    await storage.read();
    await storage.write(tokens);

    expect(await storage.read(), tokens);
    expect(plugin.values[StorageKeys.accessToken], 'access-1');
  });

  test('clear wipes both keys and the cache', () async {
    await storage.write(tokens);
    await storage.clear();

    expect(plugin.deleteCount, 2);
    expect(plugin.values, isEmpty);
    expect(await storage.read(), isNull);
  });
}
