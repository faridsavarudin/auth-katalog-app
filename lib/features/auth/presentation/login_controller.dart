import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/app_failure.dart';
import '../../../di/providers.dart';
import 'auth_controller.dart';

/// Drives the login form.
///
/// It is separate from [AuthController] so a failed login shows an error *on
/// the login screen* instead of turning the whole session state into an error
/// (which would blank out the app shell).
class LoginController extends AsyncNotifier<void> {
  @override
  void build() {}

  Future<bool> submit({
    required String username,
    required String password,
  }) async {
    state = const AsyncValue<void>.loading();
    try {
      await ref
          .read(authRepositoryProvider)
          .login(username: username, password: password);

      state = const AsyncValue<void>.data(null);
      ref.read(authControllerProvider.notifier).onLoggedIn();
      return true;
    } on AppFailure catch (failure, stackTrace) {
      state = AsyncValue<void>.error(failure, stackTrace);
      return false;
    }
  }
}

final loginControllerProvider =
    AsyncNotifierProvider.autoDispose<LoginController, void>(
      LoginController.new,
    );
