import 'package:flutter/foundation.dart';

enum BillingUnit { day, week, month, year }

/// How often a subscription is charged: every [count] [unit]s.
@immutable
class BillingPeriod {
  const BillingPeriod(this.count, this.unit);

  final int count;
  final BillingUnit unit;

  /// Reads Google Play's ISO 8601 form (`P1M`, `P1Y`, `P3M`, `P4W`). Null
  /// for one that is not a whole number of a single unit.
  static BillingPeriod? parse(String iso) {
    final match = RegExp(r'^P(\d+)([DWMY])$').firstMatch(iso);
    if (match == null) return null;
    return BillingPeriod(int.parse(match[1]!), switch (match[2]) {
      'D' => BillingUnit.day,
      'W' => BillingUnit.week,
      'M' => BillingUnit.month,
      _ => BillingUnit.year,
    });
  }

  @override
  bool operator ==(Object other) => other is BillingPeriod && other.count == count && other.unit == unit;

  @override
  int get hashCode => Object.hash(count, unit);

  @override
  String toString() => '$count ${unit.name}';
}

/// A plan as the store sells it to this user, in their currency.
@immutable
class StoreProduct {
  const StoreProduct({
    required this.id,
    required this.title,
    required this.description,
    required this.price,
    this.key = '',
    this.period,
    this.source,
  });

  final String id;

  /// Tells apart two base plans of one Google Play product.
  final String key;
  final String title;
  final String description;

  /// The store's own text, currency included. Show it as it is.
  final String price;

  /// Null when the store does not say; then show no period rather than a
  /// guess.
  final BillingPeriod? period;

  /// The store's own object, for [PurchaseStore.buy].
  final Object? source;
}

enum StorePurchaseStatus { pending, purchased, canceled, failed }

/// What the store says happened to a purchase. Not proof of anything: only
/// the backend's answer unlocks what was bought.
@immutable
class StorePurchase {
  const StorePurchase({
    required this.productId,
    required this.token,
    required this.status,
    this.needsFinish = true,
    this.source,
  });

  final String productId;

  /// What the backend asks the store about: the signed transaction (App
  /// Store) or the purchase token (Google Play). A secret: never log it.
  final String token;
  final StorePurchaseStatus status;

  /// Whether the store still waits for [PurchaseStore.finish].
  final bool needsFinish;
  final Object? source;

  @override
  String toString() => 'StorePurchase($productId, ${status.name})';
}

/// The App Store or Google Play. `InAppPurchaseStore` is the real one; tests
/// use a fake.
abstract interface class PurchaseStore {
  /// `app_store` or `google_play`, as the backend knows it.
  String get id;

  /// Everything that happens to purchases, also to those of an earlier run
  /// and those made outside the app.
  Stream<List<StorePurchase>> get purchases;

  Future<bool> isAvailable();

  Future<List<StoreProduct>> products(Set<String> ids);

  /// Shows the store's payment sheet; the outcome comes on [purchases].
  /// [accountToken] ties the purchase to the signed-in account.
  Future<void> buy(StoreProduct product, {required String accountToken});

  /// Asks for purchases that were paid but never finished, without showing
  /// the user anything. They come on [purchases].
  Future<void> recoverUnfinished();

  /// For the "Restore purchases" button.
  Future<void> restore();

  /// Tells the store the purchase was delivered. Only after the backend
  /// granted it: Google Play gives the money back for a purchase that is not
  /// finished within three days, which is what should happen to one that was
  /// never delivered.
  Future<void> finish(StorePurchase purchase);
}
