import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/error/app_failure.dart';
import '../../../di/providers.dart';
import '../data/models/product.dart';
import '../data/models/product_page.dart';
import 'catalog_state.dart';
import 'search_query_controller.dart';

/// Catalog list: first page, infinite scroll and search, all in one place.
///
/// Watching [searchQueryProvider] means a settled search term automatically
/// re-runs `build()` — there is no manual "reset the list then fetch" dance.
class CatalogController extends AsyncNotifier<CatalogState> {
  /// Incremented on every (re)build so an in-flight `loadMore` belonging to a
  /// previous query can detect that it is stale and drop its result.
  int _generation = 0;

  @override
  Future<CatalogState> build() async {
    _generation++;
    final query = ref.watch(searchQueryProvider);

    final page = await _fetchPage(query: query, skip: 0);

    return CatalogState(items: page.products, total: page.total, query: query);
  }

  Future<ProductPage> _fetchPage({required String query, required int skip}) {
    final repository = ref.read(productRepositoryProvider);
    return query.isEmpty
        ? repository.fetchProducts(skip: skip, limit: AppConfig.pageSize)
        : repository.searchProducts(
            query: query,
            skip: skip,
            limit: AppConfig.pageSize,
          );
  }

  /// Appends the next page. Safe to call repeatedly from a scroll listener:
  /// it is a no-op while a page is already loading or when everything is shown.
  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || current.isLoadingMore || !current.hasMore) {
      return;
    }

    final generation = _generation;
    state = AsyncData(
      current.copyWith(isLoadingMore: true, loadMoreFailure: null),
    );

    try {
      final page = await _fetchPage(
        query: current.query,
        skip: current.items.length,
      );
      if (generation != _generation) {
        return;
      }
      state = AsyncData(
        current.copyWith(
          items: <Product>[...current.items, ...page.products],
          total: page.total,
          isLoadingMore: false,
        ),
      );
    } on AppFailure catch (failure) {
      if (generation != _generation) {
        return;
      }
      // A failed "load more" must not destroy the list already on screen.
      state = AsyncData(
        current.copyWith(isLoadingMore: false, loadMoreFailure: failure),
      );
    }
  }

  /// Pull-to-refresh: rebuilds from scratch and waits for the new first page,
  /// so the `RefreshIndicator` spinner disappears at the right moment.
  Future<void> refresh() async {
    ref.invalidateSelf();
    await future;
  }
}

final catalogControllerProvider =
    AsyncNotifierProvider.autoDispose<CatalogController, CatalogState>(
      CatalogController.new,
    );
