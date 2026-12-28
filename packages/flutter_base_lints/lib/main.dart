import 'package:analysis_server_plugin/plugin.dart';
import 'package:analysis_server_plugin/registry.dart';
import 'package:flutter_base_lints/src/no_cross_feature_import.dart';
import 'package:flutter_base_lints/src/no_direct_dio_in_feature.dart';

/// Entry point the Dart analysis server loads for this plugin.
///
/// It is enabled in the root `analysis_options.yaml` under `plugins:`, so it
/// runs for every package in the workspace, in the IDE and in
/// `flutter analyze`.
final plugin = FlutterBaseLintsPlugin();

/// Registers the flutter_base architecture rules.
class FlutterBaseLintsPlugin extends Plugin {
  @override
  String get name => 'flutter_base_lints';

  @override
  void register(PluginRegistry registry) {
    // A warning rule is on by default once the plugin is enabled.
    registry.registerWarningRule(NoCrossFeatureImport());
    registry.registerWarningRule(NoDirectDioInFeature());
  }
}
