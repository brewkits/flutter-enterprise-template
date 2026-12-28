import 'dart:math';

/// Fault injection controlled at runtime through `POST /__chaos`.
///
/// Faults apply to API traffic only (`/v1/**`), never to `/__*` control
/// endpoints or `/v1/health`.
class ChaosState {
  ChaosState(this._seed) : _random = Random(_seed);

  final int _seed;
  Random _random;

  /// Added to every API response.
  int latencyMs = 0;

  /// Probability (0..1) that a request fails with [failStatus] before it is
  /// processed. Seeded, so a run is reproducible.
  double failRate = 0;

  int failStatus = 503;

  /// The next N API requests fail with [failStatus] before processing.
  int failNext = 0;

  /// The next N API requests get their TCP connection closed before any
  /// processing happens.
  int closeNext = 0;

  /// The next N MUTATING requests are fully processed and committed, and then
  /// the connection is closed without sending a response — the classic
  /// "did my payment go through?" failure.
  int dropAfterCommitNext = 0;

  /// Delay inserted between "key claimed" and "committed" for mutating
  /// requests, so duplicate in-flight requests can be observed (409).
  int processingDelayMs = 0;

  /// Called around every API request, before it is processed and again before
  /// it is answered. A test holds the request there while it kills the app.
  Future<void> Function(String route, {required bool processed})? gate;

  /// Added to the clock used for `Date` and HMAC timestamp validation.
  int clockSkewMs = 0;

  /// Requests whose path starts with this prefix are rejected with
  /// [rejectStatus] (permanent business rejection).
  String? rejectPathPrefix;
  int rejectStatus = 422;

  /// The next N OTA module bodies served from the fake CDN have one byte
  /// changed, so their SHA-256 no longer matches the manifest.
  int corruptModuleNext = 0;

  /// Apps older than this (`X-App-Version`) get 426 Upgrade Required on
  /// every API call, as a backend does when it stops supporting a release.
  String? minAppVersion;

  /// Whether `X-App-Version` [version] is older than [minAppVersion]. An app
  /// that does not send its version is let through.
  bool tooOld(String? version) {
    final min = _parse(minAppVersion);
    final have = _parse(version);
    if (min == null || have == null) return false;
    for (var i = 0; i < 3; i++) {
      if (have[i] != min[i]) return have[i] < min[i];
    }
    return false;
  }

  static List<int>? _parse(String? v) {
    final m = RegExp(r'^(\d+)\.(\d+)\.(\d+)').firstMatch(v?.trim() ?? '');
    return m == null ? null : [for (var i = 1; i <= 3; i++) int.parse(m.group(i)!)];
  }

  bool roll() => failRate > 0 && _random.nextDouble() < failRate;

  void reset() {
    latencyMs = 0;
    failRate = 0;
    failStatus = 503;
    failNext = 0;
    closeNext = 0;
    dropAfterCommitNext = 0;
    processingDelayMs = 0;
    clockSkewMs = 0;
    rejectPathPrefix = null;
    rejectStatus = 422;
    corruptModuleNext = 0;
    minAppVersion = null;
    gate = null;
    _random = Random(_seed);
  }

  void apply(Map<String, dynamic> json) {
    int? asInt(String k) => json[k] is num ? (json[k] as num).toInt() : null;
    latencyMs = asInt('latency_ms') ?? latencyMs;
    failStatus = asInt('fail_status') ?? failStatus;
    failNext = asInt('fail_next') ?? failNext;
    closeNext = asInt('close_next') ?? closeNext;
    dropAfterCommitNext =
        asInt('drop_after_commit_next') ?? dropAfterCommitNext;
    clockSkewMs = asInt('clock_skew_ms') ?? clockSkewMs;
    processingDelayMs = asInt('processing_delay_ms') ?? processingDelayMs;
    rejectStatus = asInt('reject_status') ?? rejectStatus;
    corruptModuleNext = asInt('corrupt_module_next') ?? corruptModuleNext;
    if (json['fail_rate'] is num) failRate = (json['fail_rate'] as num).toDouble();
    if (json.containsKey('min_app_version')) minAppVersion = json['min_app_version'] as String?;
    if (json.containsKey('reject_path_prefix')) {
      rejectPathPrefix = json['reject_path_prefix'] as String?;
    }
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'latency_ms': latencyMs,
    'fail_rate': failRate,
    'fail_status': failStatus,
    'fail_next': failNext,
    'close_next': closeNext,
    'drop_after_commit_next': dropAfterCommitNext,
    'clock_skew_ms': clockSkewMs,
    'processing_delay_ms': processingDelayMs,
    'reject_path_prefix': rejectPathPrefix,
    'reject_status': rejectStatus,
    'corrupt_module_next': corruptModuleNext,
    'min_app_version': minAppVersion,
  };
}
