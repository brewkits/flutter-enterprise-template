import 'dart:async';

import 'package:flutter_base_mock_server/mock_server.dart';
import 'package:flutter_base_purchases/flutter_base_purchases.dart';

/// Google Play as the app sees it, selling through the mock server's
/// [Billing].
class FakeStore implements PurchaseStore {
  FakeStore(this.billing);

  final Billing billing;
  final _events = StreamController<List<StorePurchase>>.broadcast();

  /// Paid, and what the store waits for: by token.
  final unfinished = <String, StorePurchase>{};
  final finished = <String>[];
  bool available = true;
  Error? buyFailure;
  Error? finishFailure;

  /// What the user does on the payment sheet.
  StorePurchaseStatus outcome = StorePurchaseStatus.purchased;
  int sheets = 0;

  @override
  String get id => 'google_play';

  @override
  Stream<List<StorePurchase>> get purchases => _events.stream;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<List<StoreProduct>> products(Set<String> ids) async => [
    for (final p in const [
      StoreProduct(
        id: 'pro_year',
        title: 'Pro, yearly',
        description: '',
        price: r'$49.99',
        period: BillingPeriod(1, BillingUnit.year),
      ),
      StoreProduct(
        id: 'pro_month',
        title: 'Pro, monthly',
        description: 'Everything',
        price: r'$4.99',
        period: BillingPeriod(1, BillingUnit.month),
      ),
    ])
      if (ids.contains(p.id)) p,
  ];

  @override
  Future<void> buy(StoreProduct product, {required String accountToken}) async {
    sheets++;
    if (buyFailure case final e?) throw e;
    final paid = outcome == StorePurchaseStatus.purchased;
    var token = '';
    if (paid || outcome == StorePurchaseStatus.pending) {
      token = billing.sell(
        product.id,
        accountToken: accountToken,
        expiresAt: DateTime.now().add(const Duration(days: 30)),
        paid: paid,
      );
    }
    final purchase = StorePurchase(
      productId: product.id,
      token: token,
      status: outcome,
    );
    if (paid) unfinished[token] = purchase;
    _events.add([purchase]);
  }

  void emit(List<StorePurchase> purchases) => _events.add(purchases);

  @override
  Future<void> recoverUnfinished() async {
    if (unfinished.isNotEmpty) _events.add([...unfinished.values]);
  }

  @override
  Future<void> restore() async {
    if (!available) throw StateError('no store');
    _events.add([
      for (final e in billing.purchases.entries)
        if (e.value.paid)
          StorePurchase(
            productId: e.value.productId,
            token: e.key,
            status: StorePurchaseStatus.purchased,
            needsFinish: unfinished.containsKey(e.key),
          ),
    ]);
  }

  @override
  Future<void> finish(StorePurchase purchase) async {
    if (finishFailure case final e?) throw e;
    unfinished.remove(purchase.token);
    finished.add(purchase.token);
  }
}
