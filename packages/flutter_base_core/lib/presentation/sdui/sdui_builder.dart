import 'package:core_domain/services/i_feature_toggle_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/presentation/sdui/sdui_widget_factory.dart';

/// Reads a server-driven layout from [IFeatureToggleService.getJsonConfig]
/// and renders it using [SduiWidgetFactory].
///
/// Usage:
/// ```dart
/// SduiBuilder(configKey: 'home_banner')
/// ```
///
/// Returns [SizedBox.shrink] when the config is absent or unparseable.
/// The config is read synchronously from the local Remote Config cache, so
/// there is no loading state — call [IFeatureToggleService.fetchAndActivate]
/// at startup (in SplashCubit) to keep configs fresh.
class SduiBuilder extends StatelessWidget {
  const SduiBuilder({
    required this.configKey,
    this.fallback,
    super.key,
  });

  final String configKey;

  /// Rendered when the config key is absent or the schema is unknown.
  final Widget? fallback;

  @override
  Widget build(BuildContext context) {
    final config = di.get<IFeatureToggleService>().getJsonConfig(configKey);
    if (config.isEmpty) return fallback ?? const SizedBox.shrink();
    return SduiWidgetFactory.build(config);
  }
}
