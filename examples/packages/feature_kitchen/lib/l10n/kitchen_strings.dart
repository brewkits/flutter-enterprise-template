import 'package:feature_kitchen/domain/kitchen_models.dart';
import 'package:feature_kitchen/l10n/gen/kitchen_localizations.dart';
import 'package:flutter/widgets.dart';

export 'package:feature_kitchen/l10n/gen/kitchen_localizations.dart';

/// Bếp's own strings, from its ARB files (`lib/l10n/arb`: English,
/// Vietnamese, Japanese; other languages get English). The demo app
/// registers [KitchenLocalizations.delegate].
abstract final class KitchenStrings {
  /// The strings for [context]'s language. Without the delegate (a test
  /// that pumps a bare `MaterialApp`), they are looked up from the locale.
  static KitchenLocalizations of(BuildContext context) =>
      Localizations.of<KitchenLocalizations>(context, KitchenLocalizations) ??
      lookupKitchenLocalizations(_supported(Localizations.maybeLocaleOf(context)));

  static Locale _supported(Locale? locale) {
    final code = locale?.languageCode;
    return KitchenLocalizations.supportedLocales.any((l) => l.languageCode == code)
        ? Locale(code!)
        : const Locale('en');
  }
}

/// Strings built from Bếp's own types.
extension KitchenStringsOf on KitchenLocalizations {
  String column(KitchenStatus s) => switch (s) {
    KitchenStatus.accepted => columnAccepted,
    KitchenStatus.preparing => columnPreparing,
    KitchenStatus.ready => columnReady,
    KitchenStatus.collected => columnCollected,
  };

  String action(KitchenStatus s) => switch (s) {
    KitchenStatus.accepted => actionAccepted,
    KitchenStatus.preparing => actionPreparing,
    KitchenStatus.ready => actionReady,
    KitchenStatus.collected => '',
  };

  String waiting(int n) => waitingCount(n);

  String stall(String id) => stallLetter(id.startsWith('stall_') ? id.substring(6).toUpperCase() : id);
}
