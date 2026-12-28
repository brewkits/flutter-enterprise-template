/// Whether the signed-in user pays for a subscription through a store.
///
/// Deleting the account does not stop the store from charging, so the
/// account-deletion dialog says so when there is one. Registered by
/// `flutter_base_purchases`; without it [NoStoreSubscription] is, and
/// the dialog says nothing.
abstract interface class IStoreSubscription {
  /// True while a store subscription is active and will be charged again.
  bool get willBeChargedAgain;
}

/// An app that sells no subscriptions.
class NoStoreSubscription implements IStoreSubscription {
  const NoStoreSubscription();

  @override
  bool get willBeChargedAgain => false;
}
