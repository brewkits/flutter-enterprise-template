import 'package:flutter_base_core/constants/flavor.dart';

/// Validates that all required environment keys are populated before the app
/// proceeds to DI initialisation.
///
/// Call [validate] immediately after [Environment] is loaded in `main()`:
/// ```dart
/// await _configEnvironment();
/// EnvironmentValidator.validate(environment);
/// ```
///
/// Throws a [StateError] with a descriptive message on the first missing key
/// so the developer gets an actionable error instead of a cryptic null/empty
/// value deep inside a network call.
class EnvironmentValidator {
  EnvironmentValidator._();

  static const Set<Flavor> _productionFlavors = {
    Flavor.production,
    Flavor.staging,
  };

  /// Validates what every app needs and throws [StateError] if any required
  /// key is missing. An integration checks its own keys
  /// (`FlutterBaseIntegration.validateEnvironment`).
  static void validate(IEnvironment env) {
    _require(env.apiUrl, 'apiUrl', env.flavor);
    _require(env.appName, 'appName', env.flavor);

    // xApiKey is required in all non-dev flavors.
    if (env.flavor != Flavor.dev) {
      _require(env.xApiKey, 'xApiKey', env.flavor);
    }
  }

  /// The Firebase options, required in production and staging. Called by
  /// `FirebaseIntegration`: an app without it has none to give.
  static void validateFirebase(IEnvironment env) {
    if (_productionFlavors.contains(env.flavor)) {
      _require(
        env.firebaseOptionAndroidApiKey,
        'firebaseOptionAndroidApiKey',
        env.flavor,
      );
      _require(
        env.firebaseOptionAndroidAppId,
        'firebaseOptionAndroidAppId',
        env.flavor,
      );
      _require(
        env.firebaseOptionAndroidProjectId,
        'firebaseOptionAndroidProjectId',
        env.flavor,
      );
      _require(
        env.firebaseOptionIosApiKey,
        'firebaseOptionIosApiKey',
        env.flavor,
      );
      _require(
        env.firebaseOptionIosAppId,
        'firebaseOptionIosAppId',
        env.flavor,
      );
      _require(
        env.firebaseOptionIosProjectId,
        'firebaseOptionIosProjectId',
        env.flavor,
      );
    }
  }

  /// The freeRASP options, required in production and staging when the build
  /// turns freeRASP on. Called by `SecurityIntegration`.
  static void validateRasp(IEnvironment env) {
    const enableRasp = bool.fromEnvironment('ENABLE_RASP');
    if (enableRasp && _productionFlavors.contains(env.flavor)) {
      _require(
        env.raspAndroidPackageName,
        'raspAndroidPackageName',
        env.flavor,
      );
      _require(
        env.raspAndroidCertHashes,
        'raspAndroidCertHashes',
        env.flavor,
      );
      _require(
        env.raspIosBundleIds,
        'raspIosBundleIds',
        env.flavor,
      );
      _require(
        env.raspIosTeamId,
        'raspIosTeamId',
        env.flavor,
      );
      _require(
        env.raspWatcherMail,
        'raspWatcherMail',
        env.flavor,
      );
    }
  }

  static void _require(String value, String key, Flavor flavor) {
    if (value.isEmpty) {
      throw StateError(
        '[EnvironmentValidator] Missing required env key: "$key" '
        'for flavor "${flavor.name}".\n'
        'Check environment/.env.${flavor.name} and ensure all required '
        'keys are populated. See apps/flutter_base_app/environment/.env.example.',
      );
    }
  }
}
