import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/error/app_failure.dart';
import '../data/models/product.dart';

part 'catalog_state.freezed.dart';

/// UI state of the catalog list.
///
/// The first page lives in `AsyncValue` (loading / error / data), while
/// *pagination* state is kept inside the data itself: appending a page must not
/// throw the already visible list away.
@freezed
abstract class CatalogState with _$CatalogState {
  const factory CatalogState({
    @Default(<Product>[]) List<Product> items,
    @Default(0) int total,
    @Default('') String query,
    @Default(false) bool isLoadingMore,
    AppFailure? loadMoreFailure,
  }) = _CatalogState;

  const CatalogState._();

  bool get hasMore => items.length < total;

  bool get isEmpty => items.isEmpty;

  bool get isSearching => query.isNotEmpty;
}
