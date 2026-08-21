import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../di/providers.dart';

/// Whether a session exists. Deliberately coarse: the profile itself lives in
/// its own provider so that a failing `/auth/me` never logs the user out.
enum AuthStatus { authenticated, unauthenticated }

/// Single source of truth for "is the user logged in".
///
/// `build()` is asynchronous because reading the keystore is asynchronous —
/// that initial `AsyncLoading` is exactly the splash state that makes
/// auto-login work without flashing the login screen first.
class AuthController extends AsyncNotifier<AuthStatus> {
  @override
  Future<AuthStatus> build() async {
    final hasSession = await ref.watch(authRepositoryProvider).hasSession();
    return hasSession ? AuthStatus.authenticated : AuthStatus.unauthenticated;
  }

  /// Called by the login controller once tokens are already persisted.
  void onLoggedIn() {
    state = const AsyncData(AuthStatus.authenticated);
  }

  /// Explicit logout from the UI.
  Future<void> logout() async {
    await ref.read(authRepositoryProvider).logout();
    state = const AsyncData(AuthStatus.unauthenticated);
  }

  /// Called by [AuthInterceptor] when the refresh token itself was rejected.
  /// The interceptor has already wiped the storage at that point.
  void onSessionExpired() {
    if (state.value == AuthStatus.unauthenticated) {
      return;
    }
    state = const AsyncData(AuthStatus.unauthenticated);
  }
}

final authControllerProvider =
    AsyncNotifierProvider<AuthController, AuthStatus>(AuthController.new);
