import 'package:feature_pos/domain/models.dart';
import 'package:feature_pos/l10n/gen/quay_localizations.dart';
import 'package:flutter/widgets.dart';

export 'package:feature_pos/l10n/gen/quay_localizations.dart';

/// Quầy's own strings, from its ARB files (`lib/l10n/arb`: English,
/// Vietnamese, Japanese; other languages get English).
///
/// An example package keeps its texts to itself instead of adding them to
/// the base app's ARB files, which every app built on the base ships. The
/// demo app registers [QuayLocalizations.delegate] through
/// `AppExtensions.localizationsDelegates`.
abstract final class QuayStrings {
  /// The strings for [context]'s language. Without the delegate (a test
  /// that pumps a bare `MaterialApp`), they are looked up from the locale.
  static QuayLocalizations of(BuildContext context) =>
      Localizations.of<QuayLocalizations>(context, QuayLocalizations) ??
      lookupQuayLocalizations(_supported(Localizations.maybeLocaleOf(context)));

  static Locale _supported(Locale? locale) {
    final code = locale?.languageCode;
    return QuayLocalizations.supportedLocales.any((l) => l.languageCode == code)
        ? Locale(code!)
        : const Locale('en');
  }
}

/// Strings built from Quầy's own types.
extension QuayStringsOf on QuayLocalizations {
  String stallName(Stall s) => stallNamed(s.name);
  String pendingWrites(int n) => pendingWritesCount(n);
  String stockLeft(int n) => n <= 0 ? stockNone : stockCount(n);
  String charge(String amount) => chargeAmount(amount);
  String itemCount(int n) => itemCountOf(n);
  String shiftTotal(String amount) => shiftTotalOf(amount);
  String closeShiftBody(int waiting) => waiting > 0 ? closeShiftBodyWaiting(waiting) : closeShiftBodyDone;
  String noticeTitle(Stall stall) => noticeTitleAt(stallName(stall));
  String reportOrders(int n) => reportOrdersOf(n);
  String reportPaid(int n) => reportPaidOf(n);
  String reportSoldOut(int n) => reportSoldOutOf(n);
  String reportFailed(int n) => reportFailedOf(n);
  String reportQueued(int n) => reportQueuedOf(n);
  String serverMatches(String amount, int paid) => serverMatchesOf(amount, paid);
  String serverDiffers(String local, String server) => serverDiffersOf(local, server);

  String status(OrderStatus s) => switch (s) {
    OrderStatus.queued => statusQueued,
    OrderStatus.paid => statusPaid,
    OrderStatus.soldOut => statusSoldOut,
    OrderStatus.failed => statusFailed,
  };

  String statusDetail(OrderStatus s) => switch (s) {
    OrderStatus.queued => statusDetailQueued,
    OrderStatus.paid => statusDetailPaid,
    OrderStatus.soldOut => statusDetailSoldOut,
    OrderStatus.failed => statusDetailFailed,
  };
}
