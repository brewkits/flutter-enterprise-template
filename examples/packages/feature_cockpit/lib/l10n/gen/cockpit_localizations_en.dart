// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'cockpit_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class CockpitLocalizationsEn extends CockpitLocalizations {
  CockpitLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get title => 'Resilience cockpit';

  @override
  String get open => 'Open the resilience cockpit';

  @override
  String get close => 'Close';

  @override
  String get devOnly => 'Non-production builds only, against the mock server.';

  @override
  String get presets => 'Break something';

  @override
  String get resetAll => 'Switch all faults off';

  @override
  String get active => 'Switched on';

  @override
  String get noFaults => 'No faults switched on';

  @override
  String get outbox => 'Outbox queue';

  @override
  String get outboxEmpty => 'Empty: everything was sent';

  @override
  String get server => 'Server';

  @override
  String get unreachable =>
      'Mock server not reachable. The cockpit needs tools/mock_server.';

  @override
  String get money => 'Money conserved';

  @override
  String get moneyOk => 'Totals unchanged: no money created or lost.';

  @override
  String get moneyBroken => 'Totals changed!';

  @override
  String get failed => 'The mock server did not take it.';

  @override
  String get presetLostResponse =>
      'Lose the response after the server committed';

  @override
  String get presetDropStream => 'Cut the kitchen\'s order stream';

  @override
  String get presetServerErrors => 'Server answers 503 three times';

  @override
  String get presetSlow => 'Server 2 seconds slow';

  @override
  String get presetClockSkew => 'Server clock 10 minutes off';

  @override
  String get presetCorruptOta => 'Corrupt the OTA banner (bad checksum)';

  @override
  String get presetExpireTokens => 'Expire every token';

  @override
  String get presetRevokeSessions => 'Revoke every session';

  @override
  String get presetForceUpdate =>
      'Stop supporting this app version (force update)';

  @override
  String retriesCount(int n) {
    return '$n retries';
  }

  @override
  String appliedWhat(String what) {
    return 'Switched on: $what';
  }

  @override
  String get statRequests => 'Requests';

  @override
  String get statIdempotentReplays => 'Idempotent replays';

  @override
  String get statChaosFailures => 'Chaos failures';

  @override
  String get statDroppedAfterCommit => 'Responses dropped after commit';

  @override
  String get statStreamEventsReplayed => 'Events replayed on reconnect';

  @override
  String get statOpenStreams => 'Open SSE streams';

  @override
  String get statTxnCount => 'Transactions';

  @override
  String get statRefreshCalls => 'Token refreshes';

  @override
  String get statAnalyticsEvents => 'Analytics events received';
}
