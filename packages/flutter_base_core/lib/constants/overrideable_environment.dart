import 'package:flutter_base_core/app/app_setting.dart';
import 'package:flutter_base_core/constants/flavor.dart';

/// Wraps any [IEnvironment] and allows overriding [apiUrl] at runtime.
///
/// Used by the debug secret menu so QA can point a single dev/staging APK
/// at different backends without rebuilding. All other fields delegate to
/// the underlying [_base] environment.
///
/// This wrapper is ONLY applied for non-production flavors; [setupDI] guards
/// against activating it in production.
class OverrideableEnvironment implements IEnvironment {
  const OverrideableEnvironment({
    required IEnvironment base,
    required String overrideApiUrl,
  }) : _base = base,
       _overrideApiUrl = overrideApiUrl;

  final IEnvironment _base;
  final String _overrideApiUrl;

  @override
  String get apiUrl => _overrideApiUrl;

  // All other fields delegate unchanged to the compile-time environment.
  @override
  String get appName => _base.appName;
  @override
  String get xApiKey => _base.xApiKey;
  @override
  Flavor get flavor => _base.flavor;
  @override
  String get cloudFrontUrl => _base.cloudFrontUrl;
  @override
  String get firebaseOptionAndroidApiKey => _base.firebaseOptionAndroidApiKey;
  @override
  String get firebaseOptionAndroidAppId => _base.firebaseOptionAndroidAppId;
  @override
  String get firebaseOptionAndroidProjectId =>
      _base.firebaseOptionAndroidProjectId;
  @override
  String get firebaseOptionIosApiKey => _base.firebaseOptionIosApiKey;
  @override
  String get firebaseOptionIosAppId => _base.firebaseOptionIosAppId;
  @override
  String get firebaseOptionIosProjectId => _base.firebaseOptionIosProjectId;
  @override
  AppSetting toAppSetting() => _base.toAppSetting();

  @override
  String get raspAndroidPackageName => _base.raspAndroidPackageName;
  @override
  String get raspAndroidCertHashes => _base.raspAndroidCertHashes;
  @override
  String get raspIosBundleIds => _base.raspIosBundleIds;
  @override
  String get raspIosTeamId => _base.raspIosTeamId;
  @override
  String get raspWatcherMail => _base.raspWatcherMail;

  @override
  String toString() =>
      'OverrideableEnvironment(apiUrl: $_overrideApiUrl, base: $_base)';
}
