import 'dart:async';
import 'dart:convert';
import 'package:core_domain/domain/feature_flag.dart';
import 'package:core_domain/services/i_feature_toggle_service.dart';
import 'package:core_domain/storage/storage_key.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_core/app/core_global.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:flutter_base_core/services/feature_toggle_service.dart';

class FirebaseRemoteConfigToggleService implements IFeatureToggleService, FeatureFlagOverrides {
  FirebaseRemoteConfigToggleService(this._localStorage, [@visibleForTesting FirebaseRemoteConfig? config])
    : _config = config ?? FirebaseRemoteConfig.instance;

  final FirebaseRemoteConfig _config;
  final LocalStorage _localStorage;

  /// In-memory cache of QA local overrides.
  /// Loaded from storage in [init], mutated by [setLocalOverride] / [clearLocalOverride].
  final Map<String, bool> _localOverrides = {};

  /// Per-flag broadcast stream controllers — lazily created in [onFlagChanged].
  final Map<String, StreamController<bool>> _flagControllers = {};

  // ── Two-phase init (called from setupDI after allReady) ──────────────────

  @override
  Future<void> init() async {
    await _config.setConfigSettings(
      RemoteConfigSettings(
        fetchTimeout: const Duration(seconds: 10),
        minimumFetchInterval: const Duration(hours: 1),
      ),
    );
    await _config.setDefaults(featureToggleDefaults);

    // Load QA local overrides (non-production builds only).
    if (environment.flavor != Flavor.production) {
      await _loadLocalOverrides();
    }

    // Push updates to per-flag streams whenever new values were published.
    _config.onConfigUpdated.listen(
      _onRemoteConfigUpdated,
      onError: (Object e) => Log.w('[FeatureToggle] real-time updates unavailable', error: e),
    );

    Log.d('[FeatureToggle] Initialised with defaults; local overrides loaded.');
  }

  // ── IFeatureToggleService ─────────────────────────────────────────────────

  @override
  Future<void> fetchAndActivate() async {
    try {
      final updated = await _config.fetchAndActivate();
      Log.d('[FeatureToggle] fetchAndActivate (updated=$updated)');
    } on Exception catch (e) {
      Log.w(
        '[FeatureToggle] fetchAndActivate failed — using cached/default values',
        error: e,
      );
    }
  }

  @override
  bool isEnabled(FeatureFlag flag) {
    // Local QA override wins in non-production builds.
    final local = _localOverrides[flag.remoteKey];
    if (local != null) return local;
    return _config.getBool(flag.remoteKey);
  }

  @override
  Map<String, dynamic> getJsonConfig(String key) {
    try {
      final raw = _config.getString(key);
      if (raw.isEmpty) return {};
      return jsonDecode(raw) as Map<String, dynamic>;
    } on Object catch (e) {
      // Not JSON, or JSON that is not an object.
      Log.w('[FeatureToggle] getJsonConfig($key) parse error', error: e);
      return {};
    }
  }

  @override
  String getString(String key) {
    return _config.getString(key);
  }

  @override
  Stream<bool> onFlagChanged(FeatureFlag flag) {
    return _controllerFor(flag.remoteKey).stream;
  }

  // ── Local override API (called by DebugOverrideScreen) ───────────────────

  /// Sets a QA local override and persists it.
  /// No-op in production builds.
  @override
  Future<void> setLocalOverride(FeatureFlag flag, {required bool value}) async {
    if (environment.flavor == Flavor.production) return;
    _localOverrides[flag.remoteKey] = value;
    _controllerFor(flag.remoteKey).add(value);
    await _persistLocalOverrides();
    Log.d('[FeatureToggle] local override set: ${flag.remoteKey}=$value');
  }

  /// Removes a QA local override (remote value takes effect again).
  @override
  Future<void> clearLocalOverride(FeatureFlag flag) async {
    if (environment.flavor == Flavor.production) return;
    _localOverrides.remove(flag.remoteKey);
    _controllerFor(flag.remoteKey).add(_config.getBool(flag.remoteKey));
    await _persistLocalOverrides();
    Log.d('[FeatureToggle] local override cleared: ${flag.remoteKey}');
  }

  /// Removes all QA local overrides.
  @override
  Future<void> clearAllLocalOverrides() async {
    if (environment.flavor == Flavor.production) return;
    final keys = List<String>.from(_localOverrides.keys);
    _localOverrides.clear();
    for (final k in keys) {
      _flagControllers[k]?.add(_config.getBool(k));
    }
    await _localStorage.write(StorageKey.debugFlagOverrides, null);
    Log.d('[FeatureToggle] all local overrides cleared');
  }

  /// Returns the current local override for [flag], or null if none is set.
  @override
  bool? getLocalOverride(FeatureFlag flag) => _localOverrides[flag.remoteKey];

  // ── Private helpers ───────────────────────────────────────────────────────

  Future<void> _loadLocalOverrides() async {
    final raw = await _localStorage.read<String>(StorageKey.debugFlagOverrides);
    if (raw == null) return;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      _localOverrides
        ..clear()
        ..addAll(map.map((k, v) => MapEntry(k, v as bool)));
    } on Object catch (e) {
      Log.w('[FeatureToggle] Failed to parse stored flag overrides', error: e);
    }
  }

  Future<void> _persistLocalOverrides() async {
    await _localStorage.write(
      StorageKey.debugFlagOverrides,
      jsonEncode(_localOverrides),
    );
  }

  /// The update says that new values were fetched. Until they are activated,
  /// the config still answers with the old ones.
  Future<void> _onRemoteConfigUpdated(RemoteConfigUpdate event) async {
    try {
      await _config.activate();
    } on Object catch (e) {
      Log.w('[FeatureToggle] could not activate the update', error: e);
      return;
    }
    for (final key in event.updatedKeys) {
      _flagControllers[key]?.add(_localOverrides[key] ?? _config.getBool(key));
    }
    Log.d('[FeatureToggle] Remote Config updated keys: ${event.updatedKeys}');
  }

  StreamController<bool> _controllerFor(String key) {
    return _flagControllers.putIfAbsent(
      key,
      StreamController<bool>.broadcast,
    );
  }
}
