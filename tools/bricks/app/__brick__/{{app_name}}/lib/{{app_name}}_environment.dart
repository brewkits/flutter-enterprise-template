import 'package:core_domain/domain/app_setting.dart';
import 'package:flutter_base_core/constants/flavor.dart';

/// This app's own configuration, read from `--dart-define`, instead of the
/// `.env` compiled into flutter_base_core:
///
/// ```sh
/// flutter run --dart-define=APP_API_URL=https://api.example.com \
///   --dart-define=APP_ENV=dev
/// ```
class {{app_name.pascalCase()}}Environment implements IEnvironment {
  const {{app_name.pascalCase()}}Environment();

  @override
  String get apiUrl => const String.fromEnvironment('APP_API_URL', defaultValue: 'http://127.0.0.1:8787');

  @override
  String get appName => '{{app_name.titleCase()}}';

  @override
  String get xApiKey => const String.fromEnvironment('APP_API_KEY', defaultValue: 'mock-api-key');

  @override
  Flavor get flavor => const String.fromEnvironment('APP_ENV', defaultValue: 'dev').getFlavorFromString();

  @override
  String get cloudFrontUrl => '';

  // No Firebase in this app.
  @override
  String get firebaseOptionAndroidApiKey => '';
  @override
  String get firebaseOptionAndroidAppId => '';
  @override
  String get firebaseOptionAndroidProjectId => '';
  @override
  String get firebaseOptionIosApiKey => '';
  @override
  String get firebaseOptionIosAppId => '';
  @override
  String get firebaseOptionIosProjectId => '';
  // No RASP in this app.
  @override
  String get raspAndroidPackageName => '';
  @override
  String get raspAndroidCertHashes => '';
  @override
  String get raspIosBundleIds => '';
  @override
  String get raspIosTeamId => '';
  @override
  String get raspWatcherMail => '';

  @override
  AppSetting toAppSetting() => AppSetting();

  @override
  String toString() => '{{app_name.pascalCase()}}Environment(flavor: $flavor, apiUrl: $apiUrl)';
}
