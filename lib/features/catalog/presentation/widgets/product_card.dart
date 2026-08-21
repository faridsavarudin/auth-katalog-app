import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/price_formatter.dart';
import '../../data/models/product.dart';

/// One row of the catalog.
///
/// Deliberately denser than a plain title/price line: the discount, the stock
/// state and the rating are all information the API already returns, and a
/// shopper scanning a list needs them without tapping through.
class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product, required this.onTap});

  final Product product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.gapMd),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Stack(
                children: <Widget>[
                  Hero(
                    tag: 'product-image-${product.id}',
                    child: ProductImage(
                      url: product.thumbnail,
                      width: 92,
                      height: 92,
                      radius: AppTokens.radiusMd,
                    ),
                  ),
                  if (product.hasDiscount)
                    Positioned(
                      top: 4,
                      left: 4,
                      child: DiscountBadge(
                        percentage: product.discountPercentage,
                      ),
                    ),
                ],
              ),
              const SizedBox(width: AppTokens.gapMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            product.title,
                            style: theme.textTheme.titleSmall,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: AppTokens.gapSm),
                        RatingPill(rating: product.rating),
                      ],
                    ),
                    const SizedBox(height: AppTokens.gapXs),
                    Text(
                      _subtitle(),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppTokens.gapMd),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        PriceText(
                          priceInUsd: product.price,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        StockDot(stock: product.stock),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _subtitle() {
    final brand = product.brand;
    if (brand == null || brand.isEmpty) {
      return product.category;
    }
    return '$brand · ${product.category}';
  }
}

/// Rupiah amount with tabular figures so digits line up between rows.
class PriceText extends StatelessWidget {
  const PriceText({super.key, required this.priceInUsd, this.style});

  final double priceInUsd;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Text(
      PriceFormatter.fromUsd(priceInUsd),
      style: (style ?? Theme.of(context).textTheme.titleMedium)?.copyWith(
        fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
      ),
    );
  }
}

class DiscountBadge extends StatelessWidget {
  const DiscountBadge({super.key, required this.percentage});

  final double percentage;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppTokens.accent,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '-${percentage.round()}%',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: 10,
        ),
      ),
    );
  }
}

class RatingPill extends StatelessWidget {
  const RatingPill({super.key, required this.rating});

  final double rating;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Below 3 the rating stops being a selling point, so it reads as neutral
    // rather than being dressed up in the accent colour.
    final good = rating >= 3;
    final background = good
        ? theme.colorScheme.secondaryContainer
        : theme.colorScheme.surfaceContainerHighest;
    final foreground = good
        ? theme.colorScheme.onSecondaryContainer
        : theme.colorScheme.onSurfaceVariant;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppTokens.brSm,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.star_rounded, size: 13, color: foreground),
          const SizedBox(width: 2),
          Text(
            rating.toStringAsFixed(1),
            style: theme.textTheme.labelSmall?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w700,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// Stock state as a coloured dot plus a word — colour alone would be invisible
/// to anyone who cannot distinguish it.
class StockDot extends StatelessWidget {
  const StockDot({super.key, required this.stock});

  final int stock;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (Color color, String label) = switch (stock) {
      <= 0 => (theme.colorScheme.error, 'Habis'),
      < 10 => (AppTokens.accent, 'Sisa $stock'),
      _ => (const Color(0xFF2E9E5B), 'Tersedia'),
    };

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// Network image with its own placeholder and error state.
class ProductImage extends StatelessWidget {
  const ProductImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.radius = 0,
    this.fit = BoxFit.cover,
  });

  final String? url;
  final double? width;
  final double? height;
  final double radius;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final placeholder = Container(
      width: width,
      height: height,
      color: scheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Icon(
        Icons.image_outlined,
        color: scheme.outline,
        size: ((width ?? height ?? 48) / 3).clamp(16, 48),
      ),
    );

    final target = url;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: (target == null || target.isEmpty)
          ? placeholder
          : CachedNetworkImage(
              imageUrl: target,
              width: width,
              height: height,
              fit: fit,
              fadeInDuration: const Duration(milliseconds: 220),
              placeholder: (BuildContext context, String _) => placeholder,
              errorWidget: (BuildContext context, String _, Object __) =>
                  placeholder,
            ),
    );
  }
}
