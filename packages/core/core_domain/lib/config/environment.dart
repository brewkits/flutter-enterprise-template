import 'package:core_domain/domain/app_setting.dart';

/// Mockable interface for [Environment] — use this in tests and validators.
abstract interface class IEnvironment {
  String get apiUrl;
  String get appName;
  String get xApiKey;
  Flavor get flavor;
  String get cloudFrontUrl;
  String get firebaseOptionAndroidApiKey;
  String get firebaseOptionAndroidAppId;
  String get firebaseOptionAndroidProjectId;
  String get firebaseOptionIosApiKey;
  String get firebaseOptionIosAppId;
  String get firebaseOptionIosProjectId;
  String get raspAndroidPackageName;
  String get raspAndroidCertHashes;
  String get raspIosBundleIds;
  String get raspIosTeamId;
  String get raspWatcherMail;
  AppSetting toAppSetting();
}

enum Flavor { dev, qc, staging, production, demo }

extension FlavorExtension on Flavor {
  String get name {
    switch (this) {
      case Flavor.dev:
        return 'dev';
      case Flavor.qc:
        return 'qc';
      case Flavor.staging:
        return 'staging';
      case Flavor.production:
        return 'production';
      case Flavor.demo:
        return 'demo';
    }
  }
}

extension FlavorStringExtension on String {
  Flavor getFlavorFromString() {
    switch (this) {
      case 'dev':
        return Flavor.dev;
      case 'qc':
        return Flavor.qc;
      case 'staging':
        return Flavor.staging;
      case 'production':
        return Flavor.production;
      case 'demo':
        return Flavor.demo;
      default:
        return Flavor.production;
    }
  }
}
