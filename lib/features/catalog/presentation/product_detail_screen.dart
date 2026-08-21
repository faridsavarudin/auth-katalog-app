import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/price_formatter.dart';
import '../../../core/widgets/app_state_views.dart';
import '../../../core/widgets/skeleton.dart';
import '../data/models/product.dart';
import 'product_detail_provider.dart';
import 'widgets/product_card.dart';

/// `GET /products/{id}`.
///
/// [previewTitle] comes from the tapped card and only keeps the app bar stable
/// while the full detail loads — everything rendered comes from the request.
class ProductDetailScreen extends ConsumerWidget {
  const ProductDetailScreen({
    super.key,
    required this.productId,
    this.previewTitle,
  });

  final int productId;
  final String? previewTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(productDetailProvider(productId));

    if (detail.hasValue) {
      return Scaffold(body: _DetailBody(product: detail.requireValue));
    }

    return Scaffold(
      appBar: AppBar(title: Text(previewTitle ?? 'Detail Produk')),
      body: detail.hasError
          ? AppErrorView(
              error: detail.error!,
              onRetry: () =>
                  ref.invalidate(productDetailProvider(productId)),
            )
          : const DetailSkeleton(),
    );
  }
}

class _DetailBody extends StatelessWidget {
  const _DetailBody({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return CustomScrollView(
      slivers: <Widget>[
        _GalleryAppBar(product: product),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.gapLg,
            AppTokens.gapXl,
            AppTokens.gapLg,
            AppTokens.gapXl * 1.5,
          ),
          sliver: SliverList(
            delegate: SliverChildListDelegate(<Widget>[
              Text(product.title, style: theme.textTheme.headlineSmall),
              const SizedBox(height: AppTokens.gapMd),
              _RatingRow(product: product),
              const SizedBox(height: AppTokens.gapLg),
              _Chips(product: product),
              const SizedBox(height: AppTokens.gapXl),
              _PriceCard(product: product),
              const SizedBox(height: AppTokens.gapXl),
              _SectionTitle('Deskripsi'),
              const SizedBox(height: AppTokens.gapMd),
              Text(
                product.description,
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.6),
              ),
              const SizedBox(height: AppTokens.gapXl),
              _SectionTitle('Informasi produk'),
              const SizedBox(height: AppTokens.gapMd),
              _SpecTable(product: product),
              if (product.reviews.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppTokens.gapXl),
                _SectionTitle('Ulasan (${product.reviews.length})'),
                const SizedBox(height: AppTokens.gapMd),
                for (final ProductReview review in product.reviews)
                  _ReviewTile(review: review),
              ],
            ]),
          ),
        ),
      ],
    );
  }
}

/// Collapsing gallery. The images list is what the API actually returns, so the
/// detail screen shows all of them rather than repeating the thumbnail.
class _GalleryAppBar extends StatefulWidget {
  const _GalleryAppBar({required this.product});

  final Product product;

  @override
  State<_GalleryAppBar> createState() => _GalleryAppBarState();
}

class _GalleryAppBarState extends State<_GalleryAppBar> {
  final PageController _pageController = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final gallery = widget.product.gallery;

    return SliverAppBar(
      pinned: true,
      expandedHeight: 340,
      backgroundColor: scheme.surface,
      flexibleSpace: FlexibleSpaceBar(
        background: ColoredBox(
          color: scheme.surfaceContainerLow,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              PageView.builder(
                controller: _pageController,
                itemCount: gallery.isEmpty ? 1 : gallery.length,
                onPageChanged: (int page) => setState(() => _page = page),
                itemBuilder: (BuildContext context, int index) {
                  final image = ProductImage(
                    url: gallery.isEmpty ? null : gallery[index],
                    fit: BoxFit.contain,
                  );
                  // Only the first frame carries the hero tag: two heroes with
                  // the same tag on one route would throw.
                  return index == 0
                      ? Hero(
                          tag: 'product-image-${widget.product.id}',
                          child: image,
                        )
                      : image;
                },
              ),
              if (widget.product.hasDiscount)
                Positioned(
                  top: 100,
                  right: AppTokens.gapLg,
                  child: DiscountBadge(
                    percentage: widget.product.discountPercentage,
                  ),
                ),
              if (gallery.length > 1)
                Positioned(
                  bottom: AppTokens.gapLg,
                  left: 0,
                  right: 0,
                  child: _PageDots(count: gallery.length, active: _page),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PageDots extends StatelessWidget {
  const _PageDots({required this.count, required this.active});

  final int count;
  final int active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        for (int i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == active ? 20 : 7,
            height: 7,
            decoration: BoxDecoration(
              color: i == active
                  ? scheme.primary
                  : scheme.onSurfaceVariant.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
      ],
    );
  }
}

class _RatingRow extends StatelessWidget {
  const _RatingRow({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rating = product.rating;

    return Row(
      children: <Widget>[
        for (int i = 1; i <= 5; i++)
          Icon(
            rating >= i
                ? Icons.star_rounded
                : (rating >= i - 0.5
                      ? Icons.star_half_rounded
                      : Icons.star_outline_rounded),
            size: 18,
            color: theme.colorScheme.primary,
          ),
        const SizedBox(width: AppTokens.gapSm),
        Text(
          rating.toStringAsFixed(2),
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        if (product.reviews.isNotEmpty) ...<Widget>[
          const SizedBox(width: AppTokens.gapXs),
          Text(
            '· ${product.reviews.length} ulasan',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class _Chips extends StatelessWidget {
  const _Chips({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final labels = <String>[
      product.category,
      if (product.brand != null && product.brand!.isNotEmpty) product.brand!,
      ...product.tags.where((String tag) => tag != product.category),
    ];

    return Wrap(
      spacing: AppTokens.gapSm,
      runSpacing: AppTokens.gapSm,
      children: <Widget>[
        for (final String label in labels)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: AppTokens.brSm,
            ),
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}

class _PriceCard extends StatelessWidget {
  const _PriceCard({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(AppTokens.gapLg),
      decoration: BoxDecoration(
        borderRadius: AppTokens.brLg,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            scheme.primaryContainer.withValues(alpha: 0.85),
            scheme.primaryContainer.withValues(alpha: 0.45),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              PriceText(
                priceInUsd: product.price,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: scheme.onPrimaryContainer,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              StockDot(stock: product.stock),
            ],
          ),
          const SizedBox(height: AppTokens.gapSm),
          Text(
            'Harga asal ${PriceFormatter.usd(product.price)} · kurs tampilan '
            '${PriceFormatter.rupiah(AppConfig.usdToIdrRate)}/USD',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onPrimaryContainer.withValues(alpha: 0.75),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpecTable extends StatelessWidget {
  const _SpecTable({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final dimensions = product.dimensions;
    final rows = <(IconData, String, String)>[
      if (product.sku != null) (Icons.qr_code_2_rounded, 'SKU', product.sku!),
      if (product.hasDiscount)
        (
          Icons.local_offer_outlined,
          'Diskon tercatat',
          '${product.discountPercentage.toStringAsFixed(2)}%',
        ),
      if (product.availabilityStatus != null)
        (
          Icons.inventory_2_outlined,
          'Ketersediaan',
          product.availabilityStatus!,
        ),
      if (product.shippingInformation != null)
        (
          Icons.local_shipping_outlined,
          'Pengiriman',
          product.shippingInformation!,
        ),
      if (product.warrantyInformation != null)
        (Icons.verified_outlined, 'Garansi', product.warrantyInformation!),
      if (product.returnPolicy != null)
        (Icons.assignment_return_outlined, 'Retur', product.returnPolicy!),
      if (product.minimumOrderQuantity != null)
        (
          Icons.shopping_basket_outlined,
          'Min. order',
          '${product.minimumOrderQuantity} pcs',
        ),
      if (product.weight != null)
        (Icons.scale_outlined, 'Berat', '${product.weight} g'),
      if (dimensions != null)
        (
          Icons.straighten_rounded,
          'Dimensi',
          '${dimensions.width} × ${dimensions.height} × ${dimensions.depth} cm',
        ),
    ];

    if (rows.isEmpty) {
      return const SizedBox.shrink();
    }

    return Card(
      child: Column(
        children: <Widget>[
          for (int i = 0; i < rows.length; i++) ...<Widget>[
            if (i > 0) const Divider(height: 1, indent: AppTokens.gapLg),
            _SpecRow(
              icon: rows[i].$1,
              label: rows[i].$2,
              value: rows[i].$3,
            ),
          ],
        ],
      ),
    );
  }
}

class _SpecRow extends StatelessWidget {
  const _SpecRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.gapLg,
        vertical: AppTokens.gapMd,
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 18, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: AppTokens.gapMd),
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const Spacer(),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({required this.review});

  final ProductReview review;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.gapMd),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.gapLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: theme.colorScheme.secondaryContainer,
                    child: Text(
                      review.initials,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSecondaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppTokens.gapMd),
                  Expanded(
                    child: Text(
                      review.reviewerName,
                      style: theme.textTheme.titleSmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  RatingPill(rating: review.rating),
                ],
              ),
              const SizedBox(height: AppTokens.gapMd),
              Text(
                review.comment,
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text, style: Theme.of(context).textTheme.titleMedium);
  }
}
