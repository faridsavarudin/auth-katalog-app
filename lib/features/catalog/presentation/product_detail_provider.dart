import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../di/providers.dart';
import '../data/models/product.dart';

/// `GET /products/{id}` for the detail screen.
///
/// A family keyed by product id, auto-disposed so leaving the screen releases
/// the cached product instead of growing forever.
final productDetailProvider = FutureProvider.autoDispose.family<Product, int>((
  ref,
  id,
) {
  return ref.watch(productRepositoryProvider).fetchProduct(id);
});
