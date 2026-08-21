import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/failure_mapper.dart';
import '../../../core/widgets/app_state_views.dart';
import '../../../core/widgets/async_state_view.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../auth/presentation/profile_provider.dart';
import 'catalog_controller.dart';
import 'catalog_state.dart';
import 'product_detail_screen.dart';
import 'search_query_controller.dart';
import 'widgets/product_card.dart';
import 'widgets/profile_header.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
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

    if (shouldLogout ?? false) {
      await ref.read(authControllerProvider.notifier).logout();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Katalog'),
        actions: <Widget>[
          IconButton(
            key: const Key('logout_button'),
            tooltip: 'Logout',
            icon: const Icon(Icons.logout_rounded),
            onPressed: () => _confirmLogout(context, ref),
          ),
        ],
      ),
      body: const Column(
        children: <Widget>[
          ProfileHeader(),
          _SearchField(),
          Expanded(child: _CatalogList()),
        ],
      ),
    );
  }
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

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: TextField(
        key: const Key('catalog_search_field'),
        controller: _controller,
        textInputAction: TextInputAction.search,
        onChanged: ref.read(searchQueryProvider.notifier).onChanged,
        decoration: InputDecoration(
          hintText: 'Cari produk…',
          prefixIcon: const Icon(Icons.search),
          border: const OutlineInputBorder(),
          isDense: true,
          suffixIcon: (query.isEmpty && _controller.text.isEmpty)
              ? null
              : IconButton(
                  tooltip: 'Hapus pencarian',
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _controller.clear();
                    ref.read(searchQueryProvider.notifier).clear();
                  },
                ),
        ),
      ),
    );
  }
}

class _CatalogList extends ConsumerStatefulWidget {
  const _CatalogList();

  @override
  ConsumerState<_CatalogList> createState() => _CatalogListState();
}

class _CatalogListState extends ConsumerState<_CatalogList> {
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

  /// Loads the next page slightly before the bottom is reached. The controller
  /// itself ignores redundant calls, so no debounce is needed here.
  void _onScroll() {
    if (!_scrollController.hasClients) {
      return;
    }
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 320) {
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

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogControllerProvider);

    return RefreshIndicator(
      onRefresh: _refresh,
      child: AsyncStateView<CatalogState>(
        value: catalog,
        onRetry: () => ref.invalidate(catalogControllerProvider),
        loading: const AppLoadingView(label: 'Memuat katalog…'),
        data: (CatalogState state) {
          if (state.isEmpty) {
            return _ScrollableCenter(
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
            );
          }

          return ListView.builder(
            key: const Key('catalog_list'),
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 24),
            itemCount: state.items.length + 1,
            itemBuilder: (BuildContext context, int index) {
              if (index == state.items.length) {
                return _ListFooter(
                  state: state,
                  onRetry: () =>
                      ref.read(catalogControllerProvider.notifier).loadMore(),
                );
              }

              final product = state.items[index];
              return ProductCard(
                product: product,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ProductDetailScreen(
                      productId: product.id,
                      previewTitle: product.title,
                      previewThumbnail: product.thumbnail,
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// Keeps the empty/error body scrollable so pull-to-refresh still works.
class _ScrollableCenter extends StatelessWidget {
  const _ScrollableCenter({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: child,
          ),
        );
      },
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
        padding: EdgeInsets.symmetric(vertical: 24),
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
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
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
        padding: const EdgeInsets.symmetric(vertical: 24),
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

    return const SizedBox(height: 24);
  }
}
