import 'package:flutter_base_purchases/flutter_base_purchases.dart';
import 'package:flutter_base_purchases/src/in_app_purchase_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';

PurchaseWrapper _purchase(
  PurchaseStateWrapper state, {
  bool acknowledged = false,
}) => PurchaseWrapper(
  orderId: 'o',
  packageName: 'p',
  purchaseTime: 1,
  purchaseToken: 'play-token',
  signature: '',
  products: const ['pro_month'],
  isAutoRenewing: true,
  originalJson: '',
  isAcknowledged: acknowledged,
  purchaseState: state,
);

PricingPhaseWrapper _phase(String price, String period, int micros) => PricingPhaseWrapper(
  billingCycleCount: 0,
  billingPeriod: period,
  formattedPrice: price,
  priceAmountMicros: micros,
  priceCurrencyCode: 'USD',
  recurrenceMode: RecurrenceMode.infiniteRecurring,
);

void main() {
  test(
    'Google Play: an unpaid purchase that is looked up is pending, whatever the plugin calls it',
    () {
      for (final (state, expected) in [
        (PurchaseStateWrapper.pending, StorePurchaseStatus.pending),
        (PurchaseStateWrapper.unspecified_state, StorePurchaseStatus.pending),
        (PurchaseStateWrapper.purchased, StorePurchaseStatus.purchased),
      ]) {
        final details = GooglePlayPurchaseDetails.fromPurchase(
          _purchase(state),
        ).single..status = PurchaseStatus.restored;
        final purchase = purchaseFrom(details);
        expect(purchase.status, expected, reason: '$state');
        expect(purchase.token, 'play-token');
        expect('$purchase', isNot(contains('play-token')));
      }
      final owned = GooglePlayPurchaseDetails.fromPurchase(
        _purchase(PurchaseStateWrapper.purchased, acknowledged: true),
      ).single;
      expect(purchaseFrom(owned).needsFinish, isFalse);
    },
  );

  test(
    'Google Play: base plans are sold with their price and period, offers are not',
    () {
      SubscriptionOfferDetailsWrapper plan(
        String id,
        String? offer,
        List<PricingPhaseWrapper> phases,
      ) => SubscriptionOfferDetailsWrapper(
        basePlanId: id,
        offerId: offer,
        offerTags: const [],
        offerIdToken: 't',
        pricingPhases: phases,
      );
      final products = GooglePlayProductDetails.fromProductDetails(
        ProductDetailsWrapper(
          description: '',
          name: 'Pro',
          productId: 'pro',
          productType: ProductType.subs,
          title: 'Pro',
          subscriptionOfferDetails: [
            plan('monthly', null, [_phase(r'$4.99', 'P1M', 4990000)]),
            plan('monthly', 'trial', [
              _phase('Free', 'P1W', 0),
              _phase(r'$4.99', 'P1M', 4990000),
            ]),
            plan('quarter', null, [_phase(r'$12', 'P3M', 12000000)]),
          ],
        ),
      ).map(productFrom).nonNulls.toList();
      expect(products.map((p) => (p.key, p.price, p.period)), [
        ('monthly', r'$4.99', const BillingPeriod(1, BillingUnit.month)),
        ('quarter', r'$12', const BillingPeriod(3, BillingUnit.month)),
      ]);
    },
  );

  test(
    'App Store: price and period from StoreKit 2, the signed transaction as the token',
    () {
      final product = productFrom(
        AppStoreProduct2Details.fromSK2Product(
          SK2Product(
            id: 'pro_year',
            displayName: 'Pro',
            displayPrice: r'$49.99',
            description: '',
            price: 49.99,
            type: SK2ProductType.autoRenewable,
            priceLocale: SK2PriceLocale(
              currencyCode: 'USD',
              currencySymbol: r'$',
            ),
            subscription: const SK2SubscriptionInfo(
              subscriptionGroupID: 'g',
              promotionalOffers: [],
              subscriptionPeriod: SK2SubscriptionPeriod(
                value: 1,
                unit: SK2SubscriptionPeriodUnit.year,
              ),
            ),
          ),
        ),
      )!;
      expect(
        (product.price, product.period),
        (r'$49.99', const BillingPeriod(1, BillingUnit.year)),
      );

      final purchase = unfinishedFrom(
        SK2Transaction(
          id: '9',
          originalId: '9',
          productId: 'pro_year',
          purchaseDate: '',
          appAccountToken: null,
          receiptData: 'jws',
        ),
      );
      expect((purchase.token, purchase.needsFinish), ('jws', true));
    },
  );

  test('a period that is not a whole number of one unit is not guessed', () {
    expect(
      BillingPeriod.parse('P4W'),
      const BillingPeriod(4, BillingUnit.week),
    );
    expect(
      BillingPeriod.parse('P10D'),
      const BillingPeriod(10, BillingUnit.day),
    );
    expect(BillingPeriod.parse('P1M10D'), isNull);
  });
}
