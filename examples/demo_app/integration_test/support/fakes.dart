import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_mock_server/mock_server.dart';
import 'package:flutter_base_purchases/flutter_base_purchases.dart';

/// Stands in for Google's sheet, which a test cannot tap: gives a token the
/// mock server signed for [email].
class FakeGoogle implements SocialSignIn {
  FakeGoogle(this._server, this.email);

  final MockServer _server;
  final String email;
  int signOuts = 0;

  @override
  String get id => 'google';
  @override
  String get name => 'Google';
  @override
  Widget logo(BuildContext context) => const Icon(Icons.login);
  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<SocialCredential?> authenticate() async => SocialCredential(
    provider: id,
    nonce: 'raw',
    idToken: _server.identity.issue(
      id,
      subject: 'google-$email',
      email: email,
      nonce: sha256.convert(utf8.encode('raw')).toString(),
    ),
  );

  @override
  Future<void> signOut() async => signOuts++;
}

/// Stands in for the store's payment sheet: every purchase is paid at once.
class FakeStore implements PurchaseStore {
  FakeStore(this._billing);

  final Billing _billing;
  final _events = StreamController<List<StorePurchase>>.broadcast();
  final finished = <String>[];

  @override
  String get id => 'google_play';
  @override
  Stream<List<StorePurchase>> get purchases => _events.stream;
  @override
  Future<bool> isAvailable() async => true;
  @override
  Future<List<StoreProduct>> products(Set<String> ids) async => const [
    StoreProduct(
      id: 'pro_month',
      title: 'Pro',
      description: '',
      price: r'$4.99',
      period: BillingPeriod(1, BillingUnit.month),
    ),
  ];

  @override
  Future<void> buy(StoreProduct product, {required String accountToken}) async {
    final token = _billing.sell(
      product.id,
      accountToken: accountToken,
      expiresAt: DateTime.now().add(const Duration(days: 30)),
    );
    _events.add([StorePurchase(productId: product.id, token: token, status: StorePurchaseStatus.purchased)]);
  }

  @override
  Future<void> recoverUnfinished() async {}
  @override
  Future<void> restore() async {}
  @override
  Future<void> finish(StorePurchase purchase) async => finished.add(purchase.token);
}
