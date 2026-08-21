import 'package:freezed_annotation/freezed_annotation.dart';

part 'product.freezed.dart';
part 'product.g.dart';

/// A catalog item as returned by `/products`, `/products/search` and
/// `/products/{id}`.
///
/// Only the fields the UI actually renders are modelled; dummyjson returns a
/// lot more (reviews, meta, dimensions) and parsing them would be dead weight.
@freezed
abstract class Product with _$Product {
  const factory Product({
    required int id,
    required String title,
    required String description,
    required String category,
    required double price,
    required double rating,
    @Default(0) int stock,
    @Default(0) double discountPercentage,
    String? brand,
    String? thumbnail,
    String? availabilityStatus,
    @Default(<String>[]) List<String> images,
  }) = _Product;

  const Product._();

  factory Product.fromJson(Map<String, dynamic> json) =>
      _$ProductFromJson(json);

  bool get hasDiscount => discountPercentage > 0;

  bool get isInStock => stock > 0;
}
