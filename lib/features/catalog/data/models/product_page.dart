import 'package:freezed_annotation/freezed_annotation.dart';

import 'product.dart';

part 'product_page.freezed.dart';
part 'product_page.g.dart';

/// Envelope used by every list endpoint: `{ products, total, skip, limit }`.
@freezed
abstract class ProductPage with _$ProductPage {
  const factory ProductPage({
    @Default(<Product>[]) List<Product> products,
    @Default(0) int total,
    @Default(0) int skip,
    @Default(0) int limit,
  }) = _ProductPage;

  factory ProductPage.fromJson(Map<String, dynamic> json) =>
      _$ProductPageFromJson(json);
}
