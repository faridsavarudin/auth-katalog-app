import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/widgets/app_state_views.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/catalog/presentation/home_screen.dart';

/// Chooses the root screen from the session state.
///
/// While the keystore is being read we show a splash instead of the login
/// screen: that is what makes auto-login look instant rather than flashing a
/// form the user does not need to fill in.
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(authControllerProvider);

    final Widget child;
    if (status.isLoading && !status.hasValue) {
      child = const _SplashScreen(key: ValueKey<String>('splash'));
    } else if (status.value == AuthStatus.authenticated) {
      child = const HomeScreen(key: ValueKey<String>('home'));
    } else {
      // Reading the keystore should never fail, but if it does we must not
      // strand the user on a blank screen: treat it as "not logged in".
      child = const LoginScreen(key: ValueKey<String>('login'));
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: child,
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: AppLoadingView(label: 'Menyiapkan sesi…'));
  }
}
