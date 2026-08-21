import 'package:freezed_annotation/freezed_annotation.dart';

part 'product.freezed.dart';
part 'product.g.dart';

/// A catalog item as returned by `/products`, `/products/search` and
/// `/products/{id}`.
///
/// Everything the detail screen renders is modelled, including the fields the
/// list view does not need (reviews, warranty, dimensions). They come down the
/// wire either way, so parsing them costs nothing and leaving them out would
/// mean a thinner screen than the API can support.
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
    String? sku,
    String? warrantyInformation,
    String? shippingInformation,
    String? returnPolicy,
    double? weight,
    int? minimumOrderQuantity,
    ProductDimensions? dimensions,
    @Default(<String>[]) List<String> tags,
    @Default(<String>[]) List<String> images,
    @Default(<ProductReview>[]) List<ProductReview> reviews,
  }) = _Product;

  const Product._();

  factory Product.fromJson(Map<String, dynamic> json) =>
      _$ProductFromJson(json);

  bool get hasDiscount => discountPercentage > 0;

  bool get isInStock => stock > 0;

  /// Deliberately no `discountedPrice` getter.
  ///
  /// dummyjson returns `price` and `discountPercentage` but never documents
  /// whether the discount is already baked into `price`. Deriving a second,
  /// lower price from an undocumented relationship would put an invented
  /// number in front of the user, so the discount is surfaced as the attribute
  /// it is and `price` is shown as-is.

  /// Falls back to the thumbnail so the gallery is never empty.
  List<String> get gallery {
    if (images.isNotEmpty) {
      return images;
    }
    final fallback = thumbnail;
    return fallback == null ? const <String>[] : <String>[fallback];
  }

  double get averageReviewRating {
    if (reviews.isEmpty) {
      return rating;
    }
    final total = reviews.fold<double>(
      0,
      (double sum, ProductReview review) => sum + review.rating,
    );
    return total / reviews.length;
  }
}

@freezed
abstract class ProductDimensions with _$ProductDimensions {
  const factory ProductDimensions({
    @Default(0) double width,
    @Default(0) double height,
    @Default(0) double depth,
  }) = _ProductDimensions;

  factory ProductDimensions.fromJson(Map<String, dynamic> json) =>
      _$ProductDimensionsFromJson(json);
}

@freezed
abstract class ProductReview with _$ProductReview {
  const factory ProductReview({
    @Default(0) double rating,
    @Default('') String comment,
    @Default('') String reviewerName,
    String? date,
  }) = _ProductReview;

  const ProductReview._();

  factory ProductReview.fromJson(Map<String, dynamic> json) =>
      _$ProductReviewFromJson(json);

  String get initials {
    final parts = reviewerName.trim().split(RegExp(r'\s+'));
    final letters = parts
        .where((String part) => part.isNotEmpty)
        .take(2)
        .map((String part) => part[0])
        .join();
    return letters.isEmpty ? '?' : letters.toUpperCase();
  }
}
