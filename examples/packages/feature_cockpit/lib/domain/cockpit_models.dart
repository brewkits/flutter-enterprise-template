import 'package:equatable/equatable.dart';

/// One fault the cockpit can switch on with a tap: a body for the mock
/// server's `POST /__chaos`, and the scenario it shows.
class ChaosPreset {
  const ChaosPreset({required this.id, required this.chaos, this.scenario});

  final String id;
  final Map<String, dynamic> chaos;

  /// The chaos scenario it reproduces (S6..S14), each a test in the repo.
  final String? scenario;

  /// The presets, most telling first.
  static const all = <ChaosPreset>[
    ChaosPreset(id: 'lost_response', chaos: {'drop_after_commit_next': 1}, scenario: 'S8'),
    ChaosPreset(id: 'drop_stream', chaos: {'drop_streams': true}, scenario: 'S7'),
    ChaosPreset(id: 'server_errors', chaos: {'fail_next': 3, 'fail_status': 503}),
    ChaosPreset(id: 'slow', chaos: {'latency_ms': 2000}),
    ChaosPreset(id: 'clock_skew', chaos: {'clock_skew_ms': 600000}, scenario: 'S10'),
    ChaosPreset(id: 'corrupt_ota', chaos: {'corrupt_module_next': 1}, scenario: 'S9'),
    ChaosPreset(id: 'expire_tokens', chaos: {'expire_tokens': true}),
    ChaosPreset(id: 'revoke_sessions', chaos: {'revoke_sessions': true}, scenario: 'S14'),
    ChaosPreset(id: 'force_update', chaos: {'min_app_version': '999.0.0'}, scenario: 'S13'),
  ];

  /// Switches every fault off.
  static const reset = ChaosPreset(id: 'reset', chaos: {'reset': true});
}

/// The outbox as the cockpit shows it.
class OutboxRow extends Equatable {
  const OutboxRow({
    required this.id,
    required this.method,
    required this.path,
    required this.status,
    required this.retries,
    this.group,
    this.lastError,
    this.account,
  });

  final int id;
  final String method;
  final String path;
  final String status;
  final int retries;
  final String? group;
  final String? lastError;

  /// Whose write it is (`OutboxAccount`). The cockpit shows the whole
  /// device's outbox, every account's rows: a dev tool, never in production.
  final String? account;

  @override
  List<Object?> get props => [id, method, path, status, retries, group, lastError, account];
}

/// What the mock server says about itself.
class ServerSnapshot extends Equatable {
  const ServerSnapshot({
    required this.chaos,
    required this.stats,
    required this.totals,
    required this.initialTotals,
  });

  /// Faults switched on right now (only the non-default ones).
  final Map<String, Object?> chaos;
  final Map<String, Object?> stats;
  final Map<String, int> totals;
  final Map<String, int> initialTotals;

  /// No money was created or lost: every currency's total is what it was
  /// when the server started. `null` when the server does not say.
  bool? get moneyConserved {
    if (initialTotals.isEmpty) return null;
    final keys = {...totals.keys, ...initialTotals.keys};
    return keys.every((k) => totals[k] == initialTotals[k]);
  }

  int stat(String name) => (stats[name] as num?)?.toInt() ?? 0;

  @override
  List<Object?> get props => [chaos, stats, totals, initialTotals];
}
