import 'package:feature_cockpit/l10n/gen/cockpit_localizations.dart';
import 'package:flutter/widgets.dart';

export 'package:feature_cockpit/l10n/gen/cockpit_localizations.dart';

/// The cockpit's own strings, from its ARB files (`lib/l10n/arb`: English,
/// Vietnamese, Japanese; other languages get English). The demo app
/// registers [CockpitLocalizations.delegate].
abstract final class CockpitStrings {
  /// The strings for [context]'s language. Without the delegate (a test
  /// that pumps a bare `MaterialApp`), they are looked up from the locale.
  static CockpitLocalizations of(BuildContext context) =>
      Localizations.of<CockpitLocalizations>(context, CockpitLocalizations) ??
      lookupCockpitLocalizations(_supported(Localizations.maybeLocaleOf(context)));

  static Locale _supported(Locale? locale) {
    final code = locale?.languageCode;
    return CockpitLocalizations.supportedLocales.any((l) => l.languageCode == code)
        ? Locale(code!)
        : const Locale('en');
  }

  /// The server counters the panel shows, in order.
  static const shownStats = [
    'requests',
    'idempotent_replays_total',
    'chaos_failures',
    'dropped_after_commit',
    'stream_events_replayed',
    'open_streams',
    'txn_count',
    'refresh_calls',
    'analytics_events',
  ];
}

/// Strings for the mock server's own ids (presets, counters).
extension CockpitStringsOf on CockpitLocalizations {
  String preset(String id) => switch (id) {
    'lost_response' => presetLostResponse,
    'drop_stream' => presetDropStream,
    'server_errors' => presetServerErrors,
    'slow' => presetSlow,
    'clock_skew' => presetClockSkew,
    'corrupt_ota' => presetCorruptOta,
    'expire_tokens' => presetExpireTokens,
    'revoke_sessions' => presetRevokeSessions,
    'force_update' => presetForceUpdate,
    _ => id,
  };

  String retries(int n) => retriesCount(n);

  String applied(String what) => appliedWhat(what);

  String stat(String key) => switch (key) {
    'requests' => statRequests,
    'idempotent_replays_total' => statIdempotentReplays,
    'chaos_failures' => statChaosFailures,
    'dropped_after_commit' => statDroppedAfterCommit,
    'stream_events_replayed' => statStreamEventsReplayed,
    'open_streams' => statOpenStreams,
    'txn_count' => statTxnCount,
    'refresh_calls' => statRefreshCalls,
    'analytics_events' => statAnalyticsEvents,
    _ => key,
  };
}
