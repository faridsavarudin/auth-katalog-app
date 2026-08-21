/// JSON payloads copied from the real dummyjson responses (trimmed to the
/// fields the app models), so the tests parse the same shape production does.
library;

Map<String, dynamic> loginResponse({
  String accessToken = 'access-1',
  String refreshToken = 'refresh-1',
}) => <String, dynamic>{
  'id': 1,
  'username': 'emilys',
  'email': 'emily.johnson@x.dummyjson.com',
  'firstName': 'Emily',
  'lastName': 'Johnson',
  'gender': 'female',
  'image': 'https://dummyjson.com/icon/emilys/128',
  'accessToken': accessToken,
  'refreshToken': refreshToken,
};

Map<String, dynamic> meResponse() => <String, dynamic>{
  'id': 1,
  'username': 'emilys',
  'email': 'emily.johnson@x.dummyjson.com',
  'firstName': 'Emily',
  'lastName': 'Johnson',
  'gender': 'female',
  'phone': '+81 965-431-3024',
  'image': 'https://dummyjson.com/icon/emilys/128',
};

Map<String, dynamic> productJson({int id = 1, String? title}) =>
    <String, dynamic>{
      'id': id,
      'title': title ?? 'Product $id',
      'description': 'Description of product $id',
      'category': 'beauty',
      'price': 9.99,
      'discountPercentage': 10.48,
      'rating': 2.56,
      'stock': 99,
      'brand': 'Essence',
      'availabilityStatus': 'In Stock',
      'thumbnail': 'https://cdn.dummyjson.com/p/$id/thumbnail.webp',
      'images': <String>['https://cdn.dummyjson.com/p/$id/1.webp'],
    };

Map<String, dynamic> productsResponse({
  required int total,
  required int skip,
  required int limit,
  int? count,
}) {
  final int remaining = total - skip < 0 ? 0 : total - skip;
  final int size = count ?? (remaining < limit ? remaining : limit);
  return <String, dynamic>{
    'products': <Map<String, dynamic>>[
      for (int i = 0; i < size; i++) productJson(id: skip + i + 1),
    ],
    'total': total,
    'skip': skip,
    'limit': limit,
  };
}
