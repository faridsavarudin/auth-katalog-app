import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/failure_mapper.dart';
import '../../../core/theme/app_theme.dart';
import 'login_controller.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _username = TextEditingController();
  final TextEditingController _password = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    await ref
        .read(loginControllerProvider.notifier)
        .submit(username: _username.text.trim(), password: _password.text);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(loginControllerProvider);
    final isLoading = state.isLoading;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      // The gradient covers the whole screen rather than the top fraction: a
      // partial wash left a hard seam where it met the scaffold background,
      // which looked like a rendering bug rather than a design.
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: AppTheme.headerGradient(scheme)),
        child: Stack(
          children: <Widget>[
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTokens.gapXl,
                    vertical: AppTokens.gapXl,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const _BrandMark(),
                        const SizedBox(height: AppTokens.gapXl),
                        Text(
                          'Auth Katalog',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: AppTheme.onHeader,
                          ),
                        ),
                        const SizedBox(height: AppTokens.gapXs),
                        Text(
                          'Masuk untuk melihat katalog produk.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: AppTheme.onHeader.withValues(alpha: 0.85),
                          ),
                        ),
                        const SizedBox(height: AppTokens.gapXl),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(AppTokens.gapXl),
                            child: Form(
                              key: _formKey,
                              autovalidateMode:
                                  AutovalidateMode.onUserInteraction,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  TextFormField(
                                    key: const Key('login_username_field'),
                                    controller: _username,
                                    enabled: !isLoading,
                                    textInputAction: TextInputAction.next,
                                    autocorrect: false,
                                    decoration: const InputDecoration(
                                      labelText: 'Username',
                                      prefixIcon: Icon(Icons.person_outline),
                                    ),
                                    validator: (String? value) =>
                                        (value == null || value.trim().isEmpty)
                                        ? 'Username wajib diisi'
                                        : null,
                                  ),
                                  const SizedBox(height: AppTokens.gapLg),
                                  TextFormField(
                                    key: const Key('login_password_field'),
                                    controller: _password,
                                    enabled: !isLoading,
                                    obscureText: _obscurePassword,
                                    textInputAction: TextInputAction.done,
                                    onFieldSubmitted: (String _) {
                                      if (!isLoading) {
                                        _submit();
                                      }
                                    },
                                    decoration: InputDecoration(
                                      labelText: 'Password',
                                      prefixIcon: const Icon(
                                        Icons.key_outlined,
                                      ),
                                      suffixIcon: IconButton(
                                        onPressed: () => setState(() {
                                          _obscurePassword = !_obscurePassword;
                                        }),
                                        icon: Icon(
                                          _obscurePassword
                                              ? Icons.visibility_outlined
                                              : Icons.visibility_off_outlined,
                                        ),
                                        tooltip: _obscurePassword
                                            ? 'Tampilkan password'
                                            : 'Sembunyikan password',
                                      ),
                                    ),
                                    validator: (String? value) =>
                                        (value == null || value.isEmpty)
                                        ? 'Password wajib diisi'
                                        : null,
                                  ),
                                  AnimatedSize(
                                    duration: const Duration(milliseconds: 200),
                                    child: state.hasError
                                        ? Padding(
                                            padding: const EdgeInsets.only(
                                              top: AppTokens.gapLg,
                                            ),
                                            child: _ErrorBanner(
                                              error: state.error!,
                                            ),
                                          )
                                        : const SizedBox.shrink(),
                                  ),
                                  const SizedBox(height: AppTokens.gapXl),
                                  FilledButton(
                                    key: const Key('login_submit_button'),
                                    onPressed: isLoading ? null : _submit,
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size.fromHeight(54),
                                    ),
                                    child: isLoading
                                        ? const SizedBox.square(
                                            dimension: 22,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.5,
                                            ),
                                          )
                                        : const Text('Login'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppTokens.gapLg),
                        const _DemoHint(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 76,
        height: 76,
        decoration: BoxDecoration(
          color: AppTheme.onHeader.withValues(alpha: 0.18),
          borderRadius: AppTokens.brLg,
          border: Border.all(color: AppTheme.onHeader.withValues(alpha: 0.3)),
        ),
        child: Icon(
          Icons.lock_person_rounded,
          size: 38,
          color: AppTheme.onHeader,
        ),
      ),
    );
  }
}

class _DemoHint extends StatelessWidget {
  const _DemoHint();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.gapLg,
        vertical: AppTokens.gapMd,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(
          alpha: 0.55,
        ),
        borderRadius: AppTokens.brMd,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(
            Icons.info_outline_rounded,
            size: 16,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: AppTokens.gapSm),
          Text(
            'Akun uji: emilys / emilyspass',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final failure = asAppFailure(error);

    return Container(
      key: const Key('login_error_banner'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.gapLg,
        vertical: AppTokens.gapMd,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer,
        borderRadius: AppTokens.brMd,
      ),
      child: Row(
        children: <Widget>[
          Icon(
            Icons.error_outline_rounded,
            color: theme.colorScheme.onErrorContainer,
            size: 20,
          ),
          const SizedBox(width: AppTokens.gapMd),
          Expanded(
            child: Text(
              failure.message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onErrorContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
