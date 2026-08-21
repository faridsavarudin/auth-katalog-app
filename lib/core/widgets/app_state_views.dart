import 'package:flutter/material.dart';

import '../error/app_failure.dart';
import '../error/failure_mapper.dart';

/// Centered spinner used while a first page is loading.
class AppLoadingView extends StatelessWidget {
  const AppLoadingView({super.key, this.label});

  final String? label;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const CircularProgressIndicator(),
          if (label != null) ...<Widget>[
            const SizedBox(height: 12),
            Text(label!, style: Theme.of(context).textTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}

/// Error state with a retry affordance.
///
/// It takes the raw thrown object and maps it here, so no screen can ever end
/// up rendering a blank body or a stack trace.
class AppErrorView extends StatelessWidget {
  const AppErrorView({super.key, required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final failure = asAppFailure(error);
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(_iconFor(failure), size: 48, color: theme.colorScheme.error),
            const SizedBox(height: 16),
            Text(
              _titleFor(failure),
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              failure.message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }

  IconData _iconFor(AppFailure failure) => switch (failure) {
    NetworkFailure() => Icons.wifi_off_rounded,
    ServerFailure() => Icons.cloud_off_rounded,
    SessionExpiredFailure() => Icons.lock_clock,
    InvalidCredentialsFailure() => Icons.person_off_rounded,
    UnknownFailure() => Icons.error_outline_rounded,
  };

  String _titleFor(AppFailure failure) => switch (failure) {
    NetworkFailure() => 'Kamu sedang offline',
    ServerFailure() => 'Server bermasalah',
    SessionExpiredFailure() => 'Sesi berakhir',
    InvalidCredentialsFailure() => 'Login gagal',
    UnknownFailure() => 'Terjadi kesalahan',
  };
}

/// Empty state: a successful response that simply has no rows.
class AppEmptyView extends StatelessWidget {
  const AppEmptyView({
    super.key,
    required this.title,
    this.subtitle,
    this.icon = Icons.inbox_outlined,
    this.onRetry,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 48, color: theme.colorScheme.outline),
            const SizedBox(height: 16),
            Text(
              title,
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            if (subtitle != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                subtitle!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ],
            if (onRetry != null) ...<Widget>[
              const SizedBox(height: 20),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba Lagi'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
