// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'product.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Product _$ProductFromJson(Map<String, dynamic> json) => _Product(
  id: (json['id'] as num).toInt(),
  title: json['title'] as String,
  description: json['description'] as String,
  category: json['category'] as String,
  price: (json['price'] as num).toDouble(),
  rating: (json['rating'] as num).toDouble(),
  stock: (json['stock'] as num?)?.toInt() ?? 0,
  discountPercentage: (json['discountPercentage'] as num?)?.toDouble() ?? 0,
  brand: json['brand'] as String?,
  thumbnail: json['thumbnail'] as String?,
  availabilityStatus: json['availabilityStatus'] as String?,
  sku: json['sku'] as String?,
  warrantyInformation: json['warrantyInformation'] as String?,
  shippingInformation: json['shippingInformation'] as String?,
  returnPolicy: json['returnPolicy'] as String?,
  weight: (json['weight'] as num?)?.toDouble(),
  minimumOrderQuantity: (json['minimumOrderQuantity'] as num?)?.toInt(),
  dimensions: json['dimensions'] == null
      ? null
      : ProductDimensions.fromJson(json['dimensions'] as Map<String, dynamic>),
  tags:
      (json['tags'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const <String>[],
  images:
      (json['images'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const <String>[],
  reviews:
      (json['reviews'] as List<dynamic>?)
          ?.map((e) => ProductReview.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <ProductReview>[],
);

Map<String, dynamic> _$ProductToJson(_Product instance) => <String, dynamic>{
  'id': instance.id,
  'title': instance.title,
  'description': instance.description,
  'category': instance.category,
  'price': instance.price,
  'rating': instance.rating,
  'stock': instance.stock,
  'discountPercentage': instance.discountPercentage,
  'brand': instance.brand,
  'thumbnail': instance.thumbnail,
  'availabilityStatus': instance.availabilityStatus,
  'sku': instance.sku,
  'warrantyInformation': instance.warrantyInformation,
  'shippingInformation': instance.shippingInformation,
  'returnPolicy': instance.returnPolicy,
  'weight': instance.weight,
  'minimumOrderQuantity': instance.minimumOrderQuantity,
  'dimensions': instance.dimensions,
  'tags': instance.tags,
  'images': instance.images,
  'reviews': instance.reviews,
};

_ProductDimensions _$ProductDimensionsFromJson(Map<String, dynamic> json) =>
    _ProductDimensions(
      width: (json['width'] as num?)?.toDouble() ?? 0,
      height: (json['height'] as num?)?.toDouble() ?? 0,
      depth: (json['depth'] as num?)?.toDouble() ?? 0,
    );

Map<String, dynamic> _$ProductDimensionsToJson(_ProductDimensions instance) =>
    <String, dynamic>{
      'width': instance.width,
      'height': instance.height,
      'depth': instance.depth,
    };

_ProductReview _$ProductReviewFromJson(Map<String, dynamic> json) =>
    _ProductReview(
      rating: (json['rating'] as num?)?.toDouble() ?? 0,
      comment: json['comment'] as String? ?? '',
      reviewerName: json['reviewerName'] as String? ?? '',
      date: json['date'] as String?,
    );

Map<String, dynamic> _$ProductReviewToJson(_ProductReview instance) =>
    <String, dynamic>{
      'rating': instance.rating,
      'comment': instance.comment,
      'reviewerName': instance.reviewerName,
      'date': instance.date,
    };
