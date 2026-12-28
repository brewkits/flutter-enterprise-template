/// Architecture rules for the flutter_base monorepo, as a Dart analyzer
/// plugin.
///
/// ## Rules
///
/// - `no_cross_feature_import`: a feature must not import another feature's
///   `data/` or `presentation/` layer; use its `_api` package.
/// - `no_direct_dio_in_feature`: a feature calls the API through
///   `BaseRemoteDataSource`, not `IRestClient.getDio()`, so its errors get
///   codes and its responses lose the envelope in one place.
///
/// ## Setup
///
/// The root `analysis_options.yaml` enables the plugin for the whole
/// workspace:
///
/// ```yaml
/// plugins:
///   flutter_base_lints:
///     path: packages/flutter_base_lints
/// ```
///
/// No package needs a dev_dependency on it. After changing the plugin,
/// restart the analysis server (or run `flutter analyze` again).
library;

export 'src/no_cross_feature_import.dart'
    show currentPackageName, isCrossFeatureLayerImport, packageNameOf;
export 'src/no_direct_dio_in_feature.dart'
    show isFeaturePackage, rawDioMethods, restClientTypes;
