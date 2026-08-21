import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/failure_mapper.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_state_views.dart';
import '../../../core/widgets/skeleton.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../auth/presentation/profile_provider.dart';
import 'catalog_controller.dart';
import 'catalog_state.dart';
import 'product_detail_screen.dart';
import 'search_query_controller.dart';
import 'widgets/product_card.dart';
import 'widgets/profile_header.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  /// Loads the next page a little before the bottom. The controller ignores
  /// redundant calls, so no debounce is needed here.
  void _onScroll() {
    if (!_scrollController.hasClients) {
      return;
    }
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 360) {
      ref.read(catalogControllerProvider.notifier).loadMore();
    }
  }

  /// Pull-to-refresh reloads the catalog **and** the profile.
  ///
  /// Refreshing the profile matters beyond tidiness: `/auth/me` is the only
  /// protected endpoint here (dummyjson serves `/products` without a token), so
  /// invalidating it is what lets the user re-trigger a protected fetch after
  /// the 1-minute access token has expired — the runtime proof that the
  /// interceptor refreshes silently.
  Future<void> _refresh() async {
    ref.invalidate(profileProvider);
    await ref.read(catalogControllerProvider.notifier).refresh();
  }

  Future<void> _confirmLogout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        icon: const Icon(Icons.logout_rounded),
        title: const Text('Keluar dari akun?'),
        content: const Text(
          'Token yang tersimpan akan dihapus dan kamu harus login lagi.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            key: const Key('logout_confirm_button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if ((shouldLogout ?? false) && mounted) {
      await ref.read(authControllerProvider.notifier).logout();
    }
  }

  void _openDetail(BuildContext context, int productId, String title) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ProductDetailScreen(productId: productId, previewTitle: title),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogControllerProvider);

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _refresh,
        edgeOffset: 120,
        child: CustomScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: <Widget>[
            _HomeAppBar(onLogout: _confirmLogout),
            const _PinnedSearchBar(),
            ..._catalogSlivers(catalog),
          ],
        ),
      ),
    );
  }

  List<Widget> _catalogSlivers(AsyncValue<CatalogState> catalog) {
    if (catalog.hasError && !catalog.hasValue) {
      return <Widget>[
        SliverFillRemaining(
          hasScrollBody: false,
          child: AppErrorView(
            error: catalog.error!,
            onRetry: () => ref.invalidate(catalogControllerProvider),
          ),
        ),
      ];
    }

    if (!catalog.hasValue) {
      return const <Widget>[SliverToBoxAdapter(child: CatalogSkeleton())];
    }

    final state = catalog.requireValue;

    if (state.isEmpty) {
      return <Widget>[
        SliverFillRemaining(
          hasScrollBody: false,
          child: AppEmptyView(
            title: state.isSearching
                ? 'Produk tidak ditemukan'
                : 'Katalog masih kosong',
            subtitle: state.isSearching
                ? 'Coba kata kunci lain untuk "${state.query}".'
                : 'Tarik ke bawah untuk memuat ulang.',
            icon: state.isSearching
                ? Icons.search_off_rounded
                : Icons.inventory_2_outlined,
          ),
        ),
      ];
    }

    return <Widget>[
      SliverToBoxAdapter(child: _ResultSummary(state: state)),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: AppTokens.gapLg),
        sliver: SliverList(
          key: const Key('catalog_list'),
          delegate: SliverChildBuilderDelegate((
            BuildContext context,
            int index,
          ) {
            final product = state.items[index];
            return Padding(
              padding: const EdgeInsets.only(bottom: AppTokens.gapMd),
              child: ProductCard(
                product: product,
                onTap: () => _openDetail(context, product.id, product.title),
              ),
            );
          }, childCount: state.items.length),
        ),
      ),
      SliverToBoxAdapter(
        child: _ListFooter(
          state: state,
          onRetry: () =>
              ref.read(catalogControllerProvider.notifier).loadMore(),
        ),
      ),
    ];
  }
}

/// Collapsing header: gradient wash with the profile inside, title stays put.
class _HomeAppBar extends StatelessWidget {
  const _HomeAppBar({required this.onLogout});

  final Future<void> Function() onLogout;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return SliverAppBar(
      pinned: true,
      expandedHeight: 208,
      backgroundColor: AppTheme.headerStart,
      foregroundColor: AppTheme.onHeader,
      iconTheme: const IconThemeData(color: AppTheme.onHeader),
      title: Text(
        'Katalog',
        style: Theme.of(
          context,
        ).textTheme.titleLarge?.copyWith(color: AppTheme.onHeader),
      ),
      actions: <Widget>[
        IconButton(
          key: const Key('logout_button'),
          tooltip: 'Logout',
          icon: const Icon(Icons.logout_rounded),
          onPressed: onLogout,
        ),
        const SizedBox(width: AppTokens.gapXs),
      ],
      flexibleSpace: DecoratedBox(
        decoration: BoxDecoration(gradient: AppTheme.headerGradient(scheme)),
        child: const SafeArea(
          child: Align(
            alignment: Alignment.bottomLeft,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                AppTokens.gapLg,
                0,
                AppTokens.gapLg,
                AppTokens.gapXl,
              ),
              child: ProfileHeader(),
            ),
          ),
        ),
      ),
    );
  }
}

/// Search field that sticks below the app bar while the list scrolls under it.
class _PinnedSearchBar extends ConsumerWidget {
  const _PinnedSearchBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SliverPersistentHeader(
      pinned: true,
      delegate: _SearchBarDelegate(
        background: Theme.of(context).scaffoldBackgroundColor,
        child: const _SearchField(),
      ),
    );
  }
}

class _SearchBarDelegate extends SliverPersistentHeaderDelegate {
  _SearchBarDelegate({required this.child, required this.background});

  final Widget child;
  final Color background;

  static const double _height = 76;

  @override
  double get minExtent => _height;

  @override
  double get maxExtent => _height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      height: _height,
      color: background,
      padding: const EdgeInsets.fromLTRB(
        AppTokens.gapLg,
        AppTokens.gapMd,
        AppTokens.gapLg,
        AppTokens.gapSm,
      ),
      child: child,
    );
  }

  @override
  bool shouldRebuild(_SearchBarDelegate oldDelegate) =>
      oldDelegate.child != child || oldDelegate.background != background;
}

class _SearchField extends ConsumerStatefulWidget {
  const _SearchField();

  @override
  ConsumerState<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends ConsumerState<_SearchField> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Rebuilds when the debounced value settles, to show/hide the clear button.
    final query = ref.watch(searchQueryProvider);
    final showClear = query.isNotEmpty || _controller.text.isNotEmpty;

    return TextField(
      key: const Key('catalog_search_field'),
      controller: _controller,
      textInputAction: TextInputAction.search,
      onChanged: ref.read(searchQueryProvider.notifier).onChanged,
      decoration: InputDecoration(
        hintText: 'Cari produk…',
        prefixIcon: const Icon(Icons.search_rounded),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppTokens.gapLg,
          vertical: AppTokens.gapMd,
        ),
        suffixIcon: showClear
            ? IconButton(
                tooltip: 'Hapus pencarian',
                icon: const Icon(Icons.close_rounded),
                onPressed: () {
                  _controller.clear();
                  ref.read(searchQueryProvider.notifier).clear();
                  FocusScope.of(context).unfocus();
                },
              )
            : null,
      ),
    );
  }
}

/// Small line telling the user what they are looking at.
class _ResultSummary extends StatelessWidget {
  const _ResultSummary({required this.state});

  final CatalogState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTokens.gapLg,
        AppTokens.gapXs,
        AppTokens.gapLg,
        AppTokens.gapMd,
      ),
      child: Row(
        children: <Widget>[
          Text(
            state.isSearching ? 'Hasil pencarian' : 'Semua produk',
            style: theme.textTheme.titleSmall,
          ),
          const Spacer(),
          Text(
            '${state.total} item',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bottom slot of the list: spinner, "load more" error, or end-of-list note.
class _ListFooter extends StatelessWidget {
  const _ListFooter({required this.state, required this.onRetry});

  final CatalogState state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (state.isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: AppTokens.gapXl),
        child: Center(
          child: SizedBox.square(
            dimension: 24,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      );
    }

    final failure = state.loadMoreFailure;
    if (failure != null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          AppTokens.gapLg,
          AppTokens.gapSm,
          AppTokens.gapLg,
          AppTokens.gapXl,
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                asAppFailure(failure).message,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
            TextButton(onPressed: onRetry, child: const Text('Coba Lagi')),
          ],
        ),
      );
    }

    if (!state.hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppTokens.gapXl),
        child: Center(
          child: Text(
            '${state.items.length} dari ${state.total} produk',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    return const SizedBox(height: AppTokens.gapXl);
  }
}
