import 'package:dio/dio.dart';

import '../../../core/error/app_failure.dart';
import '../../../core/error/failure_mapper.dart';
import 'models/product.dart';
import 'models/product_page.dart';

/// Read-only access to the catalog endpoints.
class ProductRepository {
  ProductRepository({required Dio client}) : _client = client;

  final Dio _client;

  Future<ProductPage> fetchProducts({required int skip, required int limit}) {
    return guardFailure(() async {
      final response = await _client.get<Map<String, dynamic>>(
        '/products',
        queryParameters: <String, dynamic>{'limit': limit, 'skip': skip},
      );
      return _asPage(response.data);
    });
  }

  Future<ProductPage> searchProducts({
    required String query,
    required int skip,
    required int limit,
  }) {
    return guardFailure(() async {
      final response = await _client.get<Map<String, dynamic>>(
        '/products/search',
        queryParameters: <String, dynamic>{
          'q': query,
          'limit': limit,
          'skip': skip,
        },
      );
      return _asPage(response.data);
    });
  }

  Future<Product> fetchProduct(int id) {
    return guardFailure(() async {
      final response = await _client.get<Map<String, dynamic>>('/products/$id');
      final data = response.data;
      if (data == null) {
        throw const UnknownFailure('Detail produk kosong.');
      }
      return Product.fromJson(data);
    });
  }

  ProductPage _asPage(Map<String, dynamic>? data) {
    if (data == null) {
      throw const UnknownFailure('Respons katalog kosong.');
    }
    return ProductPage.fromJson(data);
  }
}
