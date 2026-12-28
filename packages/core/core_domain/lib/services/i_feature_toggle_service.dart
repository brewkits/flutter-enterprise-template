import 'package:core_domain/domain/feature_flag.dart';

/// Contract for querying feature flags and server-driven configuration.
///
/// Call [fetchAndActivate] once at startup (in SplashCubit) to pull the
/// latest values from the remote source. After that, [isEnabled] and
/// [getJsonConfig] are synchronous and safe to call from any layer.
abstract class IFeatureToggleService {
  /// Fetches fresh values from the remote source and activates them.
  ///
  /// Safe to call multiple times; subsequent calls update the local cache.
  Future<void> fetchAndActivate();

  /// Returns whether [flag] is currently enabled.
  ///
  /// Checks local debug overrides first (non-production only), then falls
  /// back to the remote value, then to the compiled-in default.
  bool isEnabled(FeatureFlag flag);

  /// Returns a server-driven JSON config map stored under [key].
  ///
  /// Use this for content that changes frequently without a code release:
  /// banner campaigns, promotion lists, A/B test payloads, etc.
  /// Returns an empty map when the key is absent or the value cannot be parsed.
  Map<String, dynamic> getJsonConfig(String key);

  /// Returns a server-driven string configuration stored under [key].
  String getString(String key);

  /// Stream that emits whenever [flag]'s effective value changes.
  ///
  /// Useful for widgets that must redraw when a flag is toggled remotely
  /// (e.g. a feature banner that disappears when its flag is turned off OTA).
  Stream<bool> onFlagChanged(FeatureFlag flag);

  /// Initializes local overrides and defaults.
  Future<void> init();
}
