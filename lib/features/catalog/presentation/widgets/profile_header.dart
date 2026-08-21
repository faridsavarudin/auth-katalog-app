import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/failure_mapper.dart';
import '../../../auth/data/models/user_profile.dart';
import '../../../auth/presentation/profile_provider.dart';

/// Shows `GET /auth/me`.
///
/// This is the protected call of the app: after the access token expires
/// (1 minute), pulling to refresh re-runs it, the interceptor refreshes in the
/// background and the header simply repaints — no re-login.
class ProfileHeader extends ConsumerWidget {
  const ProfileHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: _body(context, ref, profile, theme),
    );
  }

  Widget _body(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<UserProfile> profile,
    ThemeData theme,
  ) {
    if (profile.hasValue) {
      return _ProfileTile(profile: profile.requireValue);
    }
    if (profile.hasError) {
      return _ProfileErrorTile(
        message: asAppFailure(profile.error!).message,
        onRetry: () => ref.invalidate(profileProvider),
      );
    }
    return Row(
      children: <Widget>[
        const SizedBox.square(
          dimension: 44,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        const SizedBox(width: 12),
        Text('Memuat profil…', style: theme.textTheme.bodyMedium),
      ],
    );
  }
}

class _ProfileTile extends StatelessWidget {
  const _ProfileTile({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final image = profile.image;

    return Row(
      children: <Widget>[
        CircleAvatar(
          radius: 22,
          backgroundColor: theme.colorScheme.primaryContainer,
          foregroundImage: (image == null || image.isEmpty)
              ? null
              : CachedNetworkImageProvider(image),
          child: Text(
            profile.initials,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.onPrimaryContainer,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Halo, ${profile.firstName}',
                style: theme.textTheme.titleMedium,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                profile.email,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProfileErrorTile extends StatelessWidget {
  const _ProfileErrorTile({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: <Widget>[
        Icon(Icons.person_off_outlined, color: theme.colorScheme.error),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            message,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        ),
        TextButton(onPressed: onRetry, child: const Text('Coba Lagi')),
      ],
    );
  }
}
