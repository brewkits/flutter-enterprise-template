import 'dart:async';

import 'package:core_domain/services/i_feature_toggle_service.dart';
import 'package:flutter_base_core/services/analytics_service.dart';
import 'package:injectable/injectable.dart';

/// Minimal A/B experiment assignment + exposure logging (Gap 4 — a first
/// iteration, not a full experimentation platform: no bucketing/hashing, no
/// experiment-definition registry, no statistical analysis. Variant
/// assignment is whatever the remote config value says — assign users to
/// variants server-side via Remote Config conditions/percentage rollout.
///
/// Built on [IFeatureToggleService] (not [IRemoteConfigService]/
/// [RemoteConfigService]) because that's the abstraction actually consumed
/// elsewhere (SplashCubit, LoginCubit, SDUI) — see the note in
/// RemoteConfigService's doc comment about the two overlapping Remote
/// Config wrappers in this codebase.
@lazySingleton
class ExperimentService {
  ExperimentService(this._featureToggleService, this._analyticsService);

  final IFeatureToggleService _featureToggleService;
  final AnalyticsService _analyticsService;

  static const String defaultVariant = 'control';

  /// Maps experimentKey → the variant exposure was last logged for. An
  /// exposure is re-logged whenever the RESOLVED variant actually changes
  /// for a key — not just the first time the key is ever read. [variant]
  /// always returns the live remote value, so if the earlier version of
  /// this class only logged once per key ever, a mid-session Remote Config
  /// change (a live push, or a later fetchAndActivate() elsewhere) would
  /// silently serve users a NEW variant while analytics kept recording
  /// their stale, first-observed one — corrupting experiment analysis
  /// without ever crashing or erroring.
  final _lastLoggedVariant = <String, String>{};

  /// Returns the variant assigned to [experimentKey] (e.g.
  /// `"checkout_flow_v2"`, a Remote Config string key), falling back to
  /// [defaultVariant] when unset/empty. Logs an `experiment_exposure`
  /// analytics event whenever the resolved variant for this key changes
  /// from what was last logged (including the first read).
  String variant(String experimentKey) {
    final raw = _featureToggleService.getString(experimentKey);
    final resolved = raw.isEmpty ? defaultVariant : raw;
    _logExposureIfChanged(experimentKey, resolved);
    return resolved;
  }

  void _logExposureIfChanged(String experimentKey, String variant) {
    if (_lastLoggedVariant[experimentKey] == variant) return;
    _lastLoggedVariant[experimentKey] = variant;
    unawaited(
      _analyticsService.logFeatureEvent(
        'experiment_exposure',
        params: {'experiment_key': experimentKey, 'variant': variant},
      ),
    );
  }
}
