import 'dart:async';
import 'dart:convert';

import 'package:core_domain/domain/feature_flag.dart';
import 'package:core_domain/services/i_feature_toggle_service.dart';
import 'package:core_domain/storage/storage_key.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_core/app/core_global.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:injectable/injectable.dart';

/// Default compile-time values for every [FeatureFlag].
///
/// Conservative: all experimental flags OFF. These kick in when Remote Config
/// has never been fetched (e.g. first launch with no network).
/// Default values of the base's feature flags and remote strings.
const Map<String, dynamic> featureToggleDefaults = {
  'enable_partner_demo': false,
  'enable_new_onboarding': false,
  'enable_biometric_login': false,
  'ssl_pinning_ota_payload': '',
  'ssl_pinning_cdn_url': '',
};

/// Offline fallback feature toggle service.
/// QA overrides of feature flags, kept on the device. Both toggle services
/// of the base support them; the debug screen uses them when the registered
/// [IFeatureToggleService] does.
abstract interface class FeatureFlagOverrides {
  bool? getLocalOverride(FeatureFlag flag);
  Future<void> setLocalOverride(FeatureFlag flag, {required bool value});
  Future<void> clearLocalOverride(FeatureFlag flag);
  Future<void> clearAllLocalOverrides();
}

@LazySingleton(as: IFeatureToggleService)
class LocalFeatureToggleService implements IFeatureToggleService, FeatureFlagOverrides {
  LocalFeatureToggleService(this._localStorage);

  final LocalStorage _localStorage;
  final Map<String, bool> _localOverrides = {};
  final Map<String, StreamController<bool>> _flagControllers = {};

  @override
  Future<void> init() async {
    if (environment.flavor != Flavor.production) {
      await _loadLocalOverrides();
    }
    Log.d('[LocalFeatureToggle] Initialised with defaults; local overrides loaded.');
  }

  @override
  Future<void> fetchAndActivate() async {
    // No-op offline fallback
  }

  @override
  bool isEnabled(FeatureFlag flag) {
    final local = _localOverrides[flag.remoteKey];
    if (local != null) return local;
    return featureToggleDefaults[flag.remoteKey] as bool? ?? false;
  }

  @override
  Map<String, dynamic> getJsonConfig(String key) {
    return {};
  }

  @override
  String getString(String key) {
    return featureToggleDefaults[key] as String? ?? '';
  }

  @override
  Stream<bool> onFlagChanged(FeatureFlag flag) {
    return _controllerFor(flag.remoteKey).stream;
  }

  /// Sets a QA local override and persists it.
  @override
  Future<void> setLocalOverride(FeatureFlag flag, {required bool value}) async {
    if (environment.flavor == Flavor.production) return;
    _localOverrides[flag.remoteKey] = value;
    _controllerFor(flag.remoteKey).add(value);
    await _persistLocalOverrides();
  }

  /// Removes a QA local override.
  @override
  Future<void> clearLocalOverride(FeatureFlag flag) async {
    if (environment.flavor == Flavor.production) return;
    _localOverrides.remove(flag.remoteKey);
    _controllerFor(flag.remoteKey).add(isEnabled(flag));
    await _persistLocalOverrides();
  }

  /// Removes all QA local overrides.
  @override
  Future<void> clearAllLocalOverrides() async {
    if (environment.flavor == Flavor.production) return;
    final keys = List<String>.from(_localOverrides.keys);
    _localOverrides.clear();
    for (final k in keys) {
      _flagControllers[k]?.add(featureToggleDefaults[k] as bool? ?? false);
    }
    await _localStorage.write(StorageKey.debugFlagOverrides, null);
  }

  @override
  bool? getLocalOverride(FeatureFlag flag) => _localOverrides[flag.remoteKey];

  Future<void> _loadLocalOverrides() async {
    final raw = await _localStorage.read<String>(StorageKey.debugFlagOverrides);
    if (raw == null) return;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      _localOverrides
        ..clear()
        ..addAll(map.map((k, v) => MapEntry(k, v as bool)));
    } on Object catch (e) {
      Log.w('[LocalFeatureToggle] Failed to parse stored flag overrides', error: e);
    }
  }

  Future<void> _persistLocalOverrides() async {
    await _localStorage.write(
      StorageKey.debugFlagOverrides,
      jsonEncode(_localOverrides),
    );
  }

  StreamController<bool> _controllerFor(String key) {
    return _flagControllers.putIfAbsent(
      key,
      StreamController<bool>.broadcast,
    );
  }
}
