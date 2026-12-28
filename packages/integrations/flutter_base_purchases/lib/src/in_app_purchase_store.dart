import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_base_purchases/src/purchase_store.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';

/// The App Store (StoreKit 2) and Google Play, through `in_app_purchase`.
class InAppPurchaseStore implements PurchaseStore {
  InAppPurchaseStore({InAppPurchase? plugin}) : _given = plugin;

  final InAppPurchase? _given;

  // Not in the constructor: the first use connects to the store.
  InAppPurchase get _plugin => _given ?? InAppPurchase.instance;

  final _recovered = StreamController<List<StorePurchase>>.broadcast();

  static bool get _isAndroid => defaultTargetPlatform == TargetPlatform.android;

  @override
  String get id => _isAndroid ? 'google_play' : 'app_store';

  @override
  Stream<List<StorePurchase>> get purchases => Stream.multi((out) {
    final subscriptions = [
      _plugin.purchaseStream.listen(
        (list) => out.add([...list.map(purchaseFrom)]),
        onError: out.addError,
      ),
      _recovered.stream.listen(out.add),
    ];
    out.onCancel = () => Future.wait(subscriptions.map((s) => s.cancel()));
  }, isBroadcast: true);

  @override
  Future<bool> isAvailable() => _plugin.isAvailable();

  @override
  Future<List<StoreProduct>> products(Set<String> ids) async {
    final answer = await _plugin.queryProductDetails(ids);
    if (answer.error case final error?) throw StateError('The store refused the query: ${error.code}');
    return [...answer.productDetails.map(productFrom).nonNulls];
  }

  @override
  Future<void> buy(StoreProduct product, {required String accountToken}) async {
    final opened = await _plugin.buyNonConsumable(
      purchaseParam: PurchaseParam(
        productDetails: product.source! as ProductDetails,
        applicationUserName: accountToken,
      ),
    );
    if (!opened) throw StateError('The store did not open its payment sheet');
  }

  @override
  Future<void> recoverUnfinished() async {
    // Google Play reports a finished payment only to the app that is running;
    // this asks for the rest, and shows nothing.
    if (_isAndroid) return _plugin.restorePurchases();
    final left = await SK2Transaction.unfinishedTransactions();
    if (left.isNotEmpty) _recovered.add([...left.map(unfinishedFrom)]);
  }

  @override
  Future<void> restore() => _plugin.restorePurchases();

  @override
  Future<void> finish(StorePurchase purchase) async {
    switch (purchase.source) {
      case final SK2Transaction t:
        await SK2Transaction.finish(int.parse(t.id));
      case final PurchaseDetails details:
        await _plugin.completePurchase(details);
    }
  }
}

/// A plan the paywall can show. Null for a Google Play offer (a trial, an
/// introductory price): the paywall would have to explain its phases, so
/// only base plans are sold.
@visibleForTesting
StoreProduct? productFrom(ProductDetails p) {
  StoreProduct product({
    String key = '',
    String? price,
    BillingPeriod? period,
  }) => StoreProduct(
    id: p.id,
    key: key,
    title: p.title,
    description: p.description,
    price: price ?? p.price,
    period: period,
    source: p,
  );
  switch (p) {
    case GooglePlayProductDetails(:final subscriptionIndex?):
      final plan = p.productDetails.subscriptionOfferDetails![subscriptionIndex];
      if (plan.offerId != null) return null;
      final phase = plan.pricingPhases.last;
      return product(
        key: plan.basePlanId,
        price: phase.formattedPrice,
        period: BillingPeriod.parse(phase.billingPeriod),
      );
    case AppStoreProduct2Details(:final sk2Product):
      final period = sk2Product.subscription?.subscriptionPeriod;
      return product(
        period: period == null
            ? null
            : BillingPeriod(period.value, switch (period.unit) {
                SK2SubscriptionPeriodUnit.day => BillingUnit.day,
                SK2SubscriptionPeriodUnit.week => BillingUnit.week,
                SK2SubscriptionPeriodUnit.month => BillingUnit.month,
                SK2SubscriptionPeriodUnit.year => BillingUnit.year,
              }),
      );
    default:
      return product();
  }
}

@visibleForTesting
StorePurchase purchaseFrom(PurchaseDetails p) {
  // The Android plugin calls everything it looks up "restored", also what
  // nobody has paid for yet.
  final unpaid =
      p is GooglePlayPurchaseDetails && p.billingClientPurchase.purchaseState != PurchaseStateWrapper.purchased;
  return StorePurchase(
    productId: p.productID,
    token: p.verificationData.serverVerificationData,
    status: switch (p.status) {
      PurchaseStatus.canceled => StorePurchaseStatus.canceled,
      PurchaseStatus.error => StorePurchaseStatus.failed,
      PurchaseStatus.pending => StorePurchaseStatus.pending,
      PurchaseStatus.purchased ||
      PurchaseStatus.restored => unpaid ? StorePurchaseStatus.pending : StorePurchaseStatus.purchased,
    },
    needsFinish: p.pendingCompletePurchase,
    source: p,
  );
}

@visibleForTesting
StorePurchase unfinishedFrom(SK2Transaction t) => StorePurchase(
  productId: t.productId,
  token: t.receiptData ?? '',
  status: StorePurchaseStatus.purchased,
  source: t,
);
