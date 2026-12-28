import 'package:core_domain/core_domain.dart';
import 'package:core_network_api/base_remote_data_source.dart';
import 'package:dio/dio.dart' show Options;
import 'package:feature_auth_api/feature_auth_api.dart';

class Product {
  const Product({required this.id, required this.name, required this.priceMinor});

  Product.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      name = json['name'] as String,
      priceMinor = json['price_minor'] as int;

  final String id;
  final String name;

  /// In cents: money is never a double.
  final int priceMinor;
}

/// '1234' as '$12.34'.
String money(int minor) => '\$${minor ~/ 100}.${(minor % 100).toString().padLeft(2, '0')}';

/// The shop's backend (`tools/mock_server` plays it).
class ShopApi extends BaseRemoteDataSource {
  ShopApi(super.restClient);

  static const soldOut = ApiCode('store.001');
  static const emailTaken = ApiCode('auth.010');

  /// Kept for offline: the shop also opens on a train.
  Future<List<Product>> products() async {
    final response = await get('/v1/store/products', cacheOffline: true);
    final list = (response.data as Map<String, dynamic>)['products'] as List;
    return [for (final json in list) Product.fromJson(json as Map<String, dynamic>)];
  }

  /// Orders [cart]. The same [key] never orders twice, however often it is
  /// sent. Returns the order's number.
  Future<String> order(Map<String, int> cart, {required String key}) async {
    final response = await post(
      '/v1/store/orders',
      data: {
        'lines': [
          for (final MapEntry(key: id, value: quantity) in cart.entries) {'product_id': id, 'quantity': quantity},
        ],
      },
      options: Options(extra: {'idempotency_key': key}),
    );
    return (response.data as Map<String, dynamic>)['id'] as String;
  }

  Future<NewSession> signUp({required String name, required String email, required String password}) async {
    final response = await post('/v1/auth/register', data: {'name': name, 'email': email, 'password': password});
    final data = response.data as Map<String, dynamic>;
    return NewSession(
      userId: data['id'] as int,
      accessToken: data['access_token'] as String,
      refreshToken: data['refresh_token'] as String,
      signingKey: SessionSigningKey.fromTokenPayload(data),
    );
  }
}
