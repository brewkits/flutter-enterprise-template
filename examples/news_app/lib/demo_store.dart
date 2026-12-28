import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_base_purchases/flutter_base_purchases.dart';

/// The mock server's stand-in for the App Store and Google Play, so the
/// paywall can be tried without products in a store. Every purchase is paid
/// at once, with no money. Only `tools/mock_server` accepts what it sells.
class DemoStore implements PurchaseStore {
  DemoStore(this._server);

  final String _server;
  final _purchases = StreamController<List<StorePurchase>>.broadcast();

  @override
  String get id => 'google_play';

  @override
  Stream<List<StorePurchase>> get purchases => _purchases.stream;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<List<StoreProduct>> products(Set<String> ids) async => const [
    StoreProduct(
      id: 'news_month',
      title: 'All articles',
      description: 'Demo: no money is taken',
      price: r'$2.99',
      period: BillingPeriod(1, BillingUnit.month),
    ),
  ];

  @override
  Future<void> buy(StoreProduct product, {required String accountToken}) async {
    // The server's control plane, not its API: no session, no signature.
    final answer = await Dio(BaseOptions(baseUrl: _server)).post<Map<String, dynamic>>(
      '/__sell',
      data: {'product_id': product.id, 'account_token': accountToken},
    );
    final token = (answer.data!['data'] as Map<String, dynamic>)['token'] as String;
    _purchases.add([StorePurchase(productId: product.id, token: token, status: StorePurchaseStatus.purchased)]);
  }

  @override
  Future<void> recoverUnfinished() async {}

  @override
  Future<void> restore() async {}

  @override
  Future<void> finish(StorePurchase purchase) async {}
}
