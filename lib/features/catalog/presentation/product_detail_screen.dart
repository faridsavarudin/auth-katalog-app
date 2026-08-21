import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/utils/price_formatter.dart';
import '../../../core/widgets/app_state_views.dart';
import '../../../core/widgets/async_state_view.dart';
import '../data/models/product.dart';
import 'product_detail_provider.dart';
import 'widgets/product_card.dart';

/// `GET /products/{id}`.
///
/// [previewTitle] / [previewThumbnail] come from the tapped card and are only
/// used to keep the hero transition and the app bar stable while the full
/// detail is still loading — the rendered data always comes from the request.
class ProductDetailScreen extends ConsumerWidget {
  const ProductDetailScreen({
    super.key,
    required this.productId,
    this.previewTitle,
    this.previewThumbnail,
  });

  final int productId;
  final String? previewTitle;
  final String? previewThumbnail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(productDetailProvider(productId));

    return Scaffold(
      appBar: AppBar(title: Text(previewTitle ?? 'Detail Produk')),
      body: AsyncStateView<Product>(
        value: detail,
        onRetry: () => ref.invalidate(productDetailProvider(productId)),
        loading: const AppLoadingView(label: 'Memuat detail…'),
        data: (Product product) => _DetailBody(product: product),
      ),
    );
  }
}

class _DetailBody extends StatelessWidget {
  const _DetailBody({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final discountedUsd = PriceFormatter.discountedUsd(
      product.price,
      product.discountPercentage,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: <Widget>[
        Center(
          child: Hero(
            tag: 'product-image-${product.id}',
            child: ProductThumbnail(
              url: product.thumbnail,
              size: 220,
              borderRadius: 20,
            ),
          ),
        ),
        const SizedBox(height: 24),
        Text(product.title, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            _Tag(label: product.category, icon: Icons.category_outlined),
            if (product.brand != null && product.brand!.isNotEmpty)
              _Tag(label: product.brand!, icon: Icons.storefront_outlined),
            _Tag(
              label: product.rating.toStringAsFixed(1),
              icon: Icons.star_rounded,
              highlighted: true,
            ),
            _Tag(
              label: product.isInStock ? 'Stok ${product.stock}' : 'Stok habis',
              icon: Icons.inventory_2_outlined,
            ),
          ],
        ),
        const SizedBox(height: 24),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            PriceLabel(
              priceInUsd: product.hasDiscount ? discountedUsd : product.price,
              style: theme.textTheme.headlineSmall?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (product.hasDiscount) ...<Widget>[
              const SizedBox(width: 12),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  PriceFormatter.fromUsd(product.price),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    decoration: TextDecoration.lineThrough,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Harga asal ${PriceFormatter.usd(product.price)} '
          '· kurs tampilan ${PriceFormatter.rupiah(AppConfig.usdToIdrRate)}/USD',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 24),
        Text('Deskripsi', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        Text(
          product.description,
          style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
        ),
        if (product.availabilityStatus != null) ...<Widget>[
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Icon(
                Icons.local_shipping_outlined,
                size: 18,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Text(
                product.availabilityStatus!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({
    required this.label,
    required this.icon,
    this.highlighted = false,
  });

  final String label;
  final IconData icon;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final background = highlighted
        ? theme.colorScheme.secondaryContainer
        : theme.colorScheme.surfaceContainerHighest;
    final foreground = highlighted
        ? theme.colorScheme.onSecondaryContainer
        : theme.colorScheme.onSurfaceVariant;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: foreground),
          const SizedBox(width: 4),
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(color: foreground),
          ),
        ],
      ),
    );
  }
}
