import 'package:core_domain/services/i_feature_toggle_service.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_base_core/app/app_status_repository.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/utils/device_util.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:injectable/injectable.dart';

/// Remote-config key holding the minimum app version required to keep using
/// the app (e.g. `"2.4.0"`), compared against [DeviceUtil.versionName].
///
/// Set via Firebase Remote Config (or the local `_kDefaults` map in
/// `feature_toggle_service.dart` for a compile-time default). Leave empty/unset
/// to disable enforcement entirely.
const String kMinSupportedVersionKey = 'min_supported_app_version';

/// Compares the running app's version against [kMinSupportedVersionKey] and,
/// if the app is below the minimum, flips [AppStatusRepository] to
/// [AppStatus.forceUpdate] — which the router's redirect guard turns into a
/// blocking [ForceUpdateScreen].
///
/// This existed only as unwired scaffolding before: [AppStatusRepository] and
/// [AppStatus.forceUpdate] were defined but nothing ever called
/// `updateStatus(forceUpdate)` or subscribed to `status`.
///
/// [check] only runs when explicitly called (see [registerLifecycleObserver]
/// for the other call site) — a session already past splash when the remote
/// minimum is bumped (e.g. an emergency security patch) would otherwise never
/// be blocked until the user fully restarts the app.
@lazySingleton
class MinVersionChecker with WidgetsBindingObserver {
  MinVersionChecker(
    this._featureToggleService,
    this._appStatusRepository,
    this._deviceUtil,
  );

  /// Waits for [DeviceUtil], which reads the app's version when the app
  /// starts. injectable adds that wait by itself only for a dependency
  /// registered in the same package.
  @factoryMethod
  static Future<MinVersionChecker> create(
    IFeatureToggleService featureToggleService,
    AppStatusRepository appStatusRepository,
  ) async => MinVersionChecker(
    featureToggleService,
    appStatusRepository,
    await di.getAsync<DeviceUtil>(),
  );

  final IFeatureToggleService _featureToggleService;
  final AppStatusRepository _appStatusRepository;
  final DeviceUtil _deviceUtil;

  bool _lifecycleObserverRegistered = false;

  /// Registers this checker as a [WidgetsBindingObserver] so [check] is
  /// re-run every time the app resumes from the background, not just at
  /// cold start. Call once during bootstrap (idempotent — safe to call more
  /// than once, e.g. across a Phoenix rebirth).
  void registerLifecycleObserver() {
    if (_lifecycleObserverRegistered) return;
    _lifecycleObserverRegistered = true;
    WidgetsBinding.instance.addObserver(this);
  }

  @disposeMethod
  void unregisterLifecycleObserver() {
    if (!_lifecycleObserverRegistered) return;
    _lifecycleObserverRegistered = false;
    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      check();
    }
  }

  /// Call after [IFeatureToggleService.fetchAndActivate] so the remote value
  /// is fresh (e.g. from `SplashCubit.getAppSetting`, and again on every
  /// app-resume via [registerLifecycleObserver]).
  void check() {
    final minVersion = _featureToggleService.getString(kMinSupportedVersionKey);
    if (minVersion.isEmpty) return;

    final current = _parseVersion(_deviceUtil.versionName);
    final min = _parseVersion(minVersion);
    if (current == null || min == null) {
      // Reaching here means the value wasn't parseable even after stripping
      // a semver prerelease/build suffix in _parseVersion — a genuine
      // misconfiguration (not just an expected format variation), so this is
      // logged loudly: silently no-op'ing a security-driven kill-switch is
      // the actual bug this replaces.
      Log.e(
        'MinVersionChecker: could not parse version '
        '(current="${_deviceUtil.versionName}", min="$minVersion") — '
        'skipping enforcement. This looks like a genuine misconfiguration, '
        'not a supported version format — investigate the remote config value.',
      );
      return;
    }

    if (_isLowerThan(current, min)) {
      Log.w(
        'MinVersionChecker: app version ${_deviceUtil.versionName} is below '
        'the required minimum $minVersion — forcing update.',
      );
      _appStatusRepository.updateStatus(AppStatus.forceUpdate);
    }
  }

  /// Parses a dotted version string ("2.4.0") into its numeric segments.
  /// Returns `null` if the numeric core isn't parseable.
  ///
  /// Strips a semver prerelease/build-metadata suffix first ("2.4.0-beta",
  /// "2.4.0+1") so those compare identically to plain "2.4.0" — treating them
  /// as unparseable would fail this security-driven check *open* (silently
  /// skip enforcement) rather than fail-safe, for what is just a standard
  /// version-string format, not a real misconfiguration.
  List<int>? _parseVersion(String value) {
    if (value.isEmpty) return null;
    final suffixIndex = value.indexOf(RegExp('[-+]'));
    final core = suffixIndex == -1 ? value : value.substring(0, suffixIndex);
    if (core.isEmpty) return null;

    final segments = core.split('.');
    final parsed = <int>[];
    for (final segment in segments) {
      final n = int.tryParse(segment);
      if (n == null) return null;
      parsed.add(n);
    }
    return parsed;
  }

  /// Lexicographic comparison of version segments, padding the shorter list
  /// with zeros (so `2.4` == `2.4.0`).
  bool _isLowerThan(List<int> a, List<int> b) {
    final length = a.length > b.length ? a.length : b.length;
    for (var i = 0; i < length; i++) {
      final av = i < a.length ? a[i] : 0;
      final bv = i < b.length ? b[i] : 0;
      if (av != bv) return av < bv;
    }
    return false;
  }
}
