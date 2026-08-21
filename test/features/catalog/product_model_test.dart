import 'package:auth_katalog_app/features/catalog/data/models/product.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fixtures.dart';

void main() {
  group('parsing', () {
    test('reads the fields the detail screen renders', () {
      final product = Product.fromJson(fullProductJson());

      expect(product.sku, 'BEA-ESS-ESS-001');
      expect(product.warrantyInformation, '1 week warranty');
      expect(product.shippingInformation, 'Ships in 3-5 business days');
      expect(product.returnPolicy, 'No return policy');
      expect(product.minimumOrderQuantity, 48);
      expect(product.weight, 4);
      expect(product.dimensions?.width, 15.14);
      expect(product.tags, <String>['beauty', 'mascara']);
      expect(product.reviews, hasLength(2));
      expect(product.reviews.first.reviewerName, 'Eleanor Collins');
    });

    test('tolerates a payload without the optional blocks', () {
      final product = Product.fromJson(productJson());

      expect(product.sku, isNull);
      expect(product.dimensions, isNull);
      expect(product.reviews, isEmpty);
      expect(product.tags, isEmpty);
    });
  });

  group('derived values', () {
    test('a discount is reported but never turned into a second price', () {
      const product = Product(
        id: 1,
        title: 'x',
        description: 'x',
        category: 'x',
        price: 100,
        rating: 4,
        discountPercentage: 25,
      );

      expect(product.hasDiscount, isTrue);
      // dummyjson never documents whether `price` already includes the
      // discount, so the model exposes the percentage and nothing derived.
      expect(product.price, 100);
    });

    test('no discount reads as no discount', () {
      const product = Product(
        id: 1,
        title: 'x',
        description: 'x',
        category: 'x',
        price: 100,
        rating: 4,
      );

      expect(product.hasDiscount, isFalse);
    });

    test('stock drives availability', () {
      const inStock = Product(
        id: 1,
        title: 'x',
        description: 'x',
        category: 'x',
        price: 1,
        rating: 1,
        stock: 3,
      );
      const soldOut = Product(
        id: 2,
        title: 'x',
        description: 'x',
        category: 'x',
        price: 1,
        rating: 1,
      );

      expect(inStock.isInStock, isTrue);
      expect(soldOut.isInStock, isFalse);
    });
  });

  group('gallery', () {
    test('prefers the images array', () {
      final product = Product.fromJson(fullProductJson());

      expect(product.gallery, product.images);
      expect(product.gallery, isNotEmpty);
    });

    test('falls back to the thumbnail so the carousel is never empty', () {
      const product = Product(
        id: 1,
        title: 'x',
        description: 'x',
        category: 'x',
        price: 1,
        rating: 1,
        thumbnail: 'https://example.test/thumb.webp',
      );

      expect(product.gallery, <String>['https://example.test/thumb.webp']);
    });

    test('is empty when there is no image at all', () {
      const product = Product(
        id: 1,
        title: 'x',
        description: 'x',
        category: 'x',
        price: 1,
        rating: 1,
      );

      expect(product.gallery, isEmpty);
    });
  });

  group('review initials', () {
    test('takes the first letter of the first two words', () {
      const review = ProductReview(reviewerName: 'Eleanor Grace Collins');
      expect(review.initials, 'EG');
    });

    test('handles a single name', () {
      const review = ProductReview(reviewerName: 'eleanor');
      expect(review.initials, 'E');
    });

    test('falls back to a placeholder when the name is blank', () {
      const review = ProductReview(reviewerName: '   ');
      expect(review.initials, '?');
    });
  });
}
