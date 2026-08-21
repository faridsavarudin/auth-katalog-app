import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Shimmer used for skeleton loaders.
///
/// Hand-rolled rather than pulling in a package: it is one `AnimatedBuilder`
/// plus a sliding gradient shader, and it keeps the dependency list honest.
///
/// Skeletons matter more than a spinner here — they hold the same layout the
/// real content will occupy, so the screen does not jump when data lands.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});

  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = scheme.surfaceContainerHighest;
    final highlight = Color.lerp(base, scheme.surface, 0.7) ?? base;

    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? child) {
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (Rect bounds) {
            final slide = _controller.value * 2 - 1;
            return LinearGradient(
              begin: Alignment(-1 + slide, -0.3),
              end: Alignment(1 + slide, 0.3),
              colors: <Color>[base, highlight, base],
              stops: const <double>[0.1, 0.5, 0.9],
            ).createShader(bounds);
          },
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

/// One grey block inside a skeleton.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    this.height = 14,
    this.radius = AppTokens.radiusSm,
    this.shape = BoxShape.rectangle,
  });

  const SkeletonBox.circle({super.key, required double size})
    : width = size,
      height = size,
      radius = 0,
      shape = BoxShape.circle;

  final double? width;
  final double height;
  final double radius;
  final BoxShape shape;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        shape: shape,
        borderRadius: shape == BoxShape.circle
            ? null
            : BorderRadius.circular(radius),
      ),
    );
  }
}

/// Placeholder list shown while the first catalog page is in flight.
class CatalogSkeleton extends StatelessWidget {
  const CatalogSkeleton({super.key, this.itemCount = 6});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    // A Column rather than a ListView so it can be dropped straight into a
    // sliver without fighting over unbounded height.
    return Shimmer(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.gapLg,
          vertical: AppTokens.gapSm,
        ),
        child: Column(
          children: List<Widget>.generate(
            itemCount,
            (int index) => Padding(
              padding: const EdgeInsets.only(bottom: AppTokens.gapMd),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppTokens.gapMd),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const SkeletonBox(
                        width: 92,
                        height: 92,
                        radius: AppTokens.radiusMd,
                      ),
                      const SizedBox(width: AppTokens.gapMd),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: const <Widget>[
                            SkeletonBox(height: 16),
                            SizedBox(height: AppTokens.gapSm),
                            SkeletonBox(width: 140, height: 12),
                            SizedBox(height: AppTokens.gapLg),
                            SkeletonBox(width: 110, height: 20),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Placeholder for the profile row in the home header.
class ProfileSkeleton extends StatelessWidget {
  const ProfileSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: Row(
        children: <Widget>[
          const SkeletonBox.circle(size: 52),
          const SizedBox(width: AppTokens.gapMd),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const <Widget>[
              SkeletonBox(width: 130, height: 16),
              SizedBox(height: AppTokens.gapSm),
              SkeletonBox(width: 180, height: 12),
            ],
          ),
        ],
      ),
    );
  }
}

/// Placeholder for the product detail screen.
class DetailSkeleton extends StatelessWidget {
  const DetailSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: ListView(
        padding: const EdgeInsets.all(AppTokens.gapLg),
        children: const <Widget>[
          SkeletonBox(height: 260, radius: AppTokens.radiusLg),
          SizedBox(height: AppTokens.gapXl),
          SkeletonBox(height: 26),
          SizedBox(height: AppTokens.gapMd),
          SkeletonBox(width: 180, height: 14),
          SizedBox(height: AppTokens.gapXl),
          SkeletonBox(width: 150, height: 32),
          SizedBox(height: AppTokens.gapXl),
          SkeletonBox(height: 12),
          SizedBox(height: AppTokens.gapSm),
          SkeletonBox(height: 12),
          SizedBox(height: AppTokens.gapSm),
          SkeletonBox(width: 220, height: 12),
        ],
      ),
    );
  }
}
