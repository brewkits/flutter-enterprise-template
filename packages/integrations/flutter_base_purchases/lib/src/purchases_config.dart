import 'package:flutter/widgets.dart';

/// What an app sets for its subscriptions.
class PurchasesConfig {
  const PurchasesConfig({
    required this.productIds,
    required this.termsUrl,
    required this.privacyUrl,
    this.header,
  });

  /// The subscriptions as they are named in App Store Connect and the Play
  /// Console, in the order the paywall shows them.
  final List<String> productIds;

  /// Both stores refuse a subscription page without these two.
  final String termsUrl;
  final String privacyUrl;

  /// What the user gets for the money, above the plans.
  final WidgetBuilder? header;
}
