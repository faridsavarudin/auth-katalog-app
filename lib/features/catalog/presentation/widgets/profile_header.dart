import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/failure_mapper.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../auth/data/models/user_profile.dart';
import '../../../auth/presentation/profile_provider.dart';

/// Shows `GET /auth/me` inside the gradient header.
///
/// This is the protected call of the app: once the access token expires after a
/// minute, pull-to-refresh re-runs it, the interceptor swaps the token in the
/// background, and this block simply repaints — no re-login.
class ProfileHeader extends ConsumerWidget {
  const ProfileHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);

    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      alignment: Alignment.bottomLeft,
      child: switch (profile) {
        AsyncValue<UserProfile>(hasValue: true) => _ProfileTile(
          profile: profile.requireValue,
        ),
        AsyncValue<UserProfile>(hasError: true) => _ProfileError(
          message: asAppFailure(profile.error!).message,
          onRetry: () => ref.invalidate(profileProvider),
        ),
        _ => const ProfileSkeleton(),
      },
    );
  }
}

class _ProfileTile extends StatelessWidget {
  const _ProfileTile({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const onHeader = AppTheme.onHeader;
    final image = profile.image;

    return Row(
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(2.5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: onHeader.withValues(alpha: 0.28),
          ),
          child: CircleAvatar(
            radius: 25,
            backgroundColor: onHeader.withValues(alpha: 0.18),
            foregroundImage: (image == null || image.isEmpty)
                ? null
                : CachedNetworkImageProvider(image),
            child: Text(
              profile.initials,
              style: theme.textTheme.titleMedium?.copyWith(
                color: onHeader,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(width: AppTokens.gapMd),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'Halo, ${profile.firstName} 👋',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: onHeader,
                  fontWeight: FontWeight.w700,
                ),
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                profile.email,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: onHeader.withValues(alpha: 0.82),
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

class _ProfileError extends StatelessWidget {
  const _ProfileError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const onHeader = AppTheme.onHeader;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.gapMd,
        vertical: AppTokens.gapSm,
      ),
      decoration: BoxDecoration(
        color: onHeader.withValues(alpha: 0.14),
        borderRadius: AppTokens.brMd,
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.person_off_outlined, color: onHeader, size: 20),
          const SizedBox(width: AppTokens.gapMd),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(color: onHeader),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(foregroundColor: onHeader),
            child: const Text('Coba Lagi'),
          ),
        ],
      ),
    );
  }
}
