import 'envelope.dart';

/// One subscription as the store has it.
class StoreSubscription {
  StoreSubscription(this.store, this.productId, this.accountToken, this.expiresAt, {required this.paid});

  final String store;
  final String productId;

  /// The account the app named when it bought (`appAccountToken` on the App
  /// Store, `obfuscatedAccountId` on Google Play). Null for a purchase made
  /// outside the app.
  final String? accountToken;
  DateTime expiresAt;

  /// False while the payment is pending (cash at a shop, a parent's yes).
  bool paid;
  bool willRenew = true;

  /// The user it was granted to.
  int? ownerId;
}

/// The stores' records and what this backend granted from them.
///
/// [sell] is the store's side; [redeem] and [entitlementOf] are the
/// backend's. A real backend asks the App Store Server API or the Google Play
/// Developer API about the token, and listens to their notifications for
/// renewals, refunds and cancellations.
class Billing {
  final Map<String, StoreSubscription> purchases = <String, StoreSubscription>{};
  final Map<int, String> _accountTokens = <int, String>{};
  int _seq = 0;

  /// How often a purchase was presented: a retry must not grant twice.
  int redeemCalls = 0;

  /// The opaque id the app gives the store for [userId]. A UUID, because the
  /// App Store takes nothing else, and it says nothing about the user.
  String accountTokenOf(int userId) =>
      _accountTokens.putIfAbsent(userId, () => '00000000-0000-4000-8000-${userId.toString().padLeft(12, '0')}');

  /// The user pays in the store: returns the token the store gives the app.
  String sell(
    String productId, {
    required DateTime expiresAt,
    String? accountToken,
    String store = 'google_play',
    bool paid = true,
  }) {
    final token = 'store-purchase-${++_seq}';
    purchases[token] = StoreSubscription(store, productId, accountToken, expiresAt, paid: paid);
    return token;
  }

  /// Grants the purchase behind [token] to [userId]. The same purchase
  /// presented again changes nothing.
  void redeem(int userId, {required String store, required String productId, required String token}) {
    redeemCalls++;
    final purchase = purchases[token];
    if (purchase == null || purchase.store != store || purchase.productId != productId) {
      throw ApiFailure(422, Codes.purchaseRejected, 'The store does not know this purchase');
    }
    if (!purchase.paid) throw ApiFailure(409, Codes.purchasePending, 'Not paid yet');
    final boughtFor = purchase.accountToken;
    final otherAccount = boughtFor != null && boughtFor != accountTokenOf(userId);
    final owner = purchase.ownerId;
    if (otherAccount || (owner != null && owner != userId)) {
      throw ApiFailure(409, Codes.purchaseOfAnotherAccount, 'This purchase belongs to another account');
    }
    purchase.ownerId = userId;
  }

  Map<String, dynamic> entitlementOf(int userId, DateTime now) {
    StoreSubscription? best;
    for (final p in purchases.values) {
      if (p.ownerId != userId || !p.expiresAt.isAfter(now)) continue;
      if (best == null || p.expiresAt.isAfter(best.expiresAt)) best = p;
    }
    return <String, dynamic>{
      'account_token': accountTokenOf(userId),
      'active': best != null,
      'product_id': best?.productId,
      'store': best?.store,
      'expires_at': best?.expiresAt.toUtc().toIso8601String(),
      'will_renew': best?.willRenew ?? false,
    };
  }

  void reset() {
    purchases.clear();
    _accountTokens.clear();
    _seq = 0;
    redeemCalls = 0;
  }
}
