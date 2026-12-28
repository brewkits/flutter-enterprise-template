import 'package:core_domain/config/environment.dart';
import 'package:core_domain/domain/app_setting.dart';
import 'package:envied/envied.dart';

export 'package:core_domain/config/environment.dart';

part 'flavor.g.dart';

@Envied(path: 'environment/.env', obfuscate: true)
final class Environment implements IEnvironment {
  @EnviedField(varName: 'env', defaultValue: 'dev')
  final String env = _Environment.env;
  // No defaultValue: build_runner fails if apiUrl is missing from .env,
  // preventing a build from silently shipping with a placeholder URL.
  @override
  @EnviedField(varName: 'apiUrl')
  final String apiUrl = _Environment.apiUrl;
  @override
  @EnviedField(varName: 'appName', defaultValue: 'BaseFlutter')
  final String appName = _Environment.appName;
  // No defaultValue: build_runner fails if xApiKey is missing from .env.
  @override
  @EnviedField(varName: 'xApiKey')
  final String xApiKey = _Environment.xApiKey;
  @override
  @EnviedField(varName: 'cloudFrontUrl', defaultValue: '')
  final String cloudFrontUrl = _Environment.cloudFrontUrl;
  @EnviedField(varName: 'numberFileAttach', defaultValue: 10)
  final int numberFileAttach = _Environment.numberFileAttach;
  @EnviedField(varName: 'totalFileLengthAttach', defaultValue: 20.0)
  final double totalFileLengthAttach = _Environment.totalFileLengthAttach;

  @override
  @EnviedField(varName: 'firebaseOptionAndroidApiKey', defaultValue: '')
  final String firebaseOptionAndroidApiKey =
      _Environment.firebaseOptionAndroidApiKey;
  @override
  @EnviedField(varName: 'firebaseOptionAndroidAppId', defaultValue: '')
  final String firebaseOptionAndroidAppId =
      _Environment.firebaseOptionAndroidAppId;
  @EnviedField(
    varName: 'firebaseOptionAndroidMessagingSenderId',
    defaultValue: '',
  )
  final String firebaseOptionAndroidMessagingSenderId =
      _Environment.firebaseOptionAndroidMessagingSenderId;
  @override
  @EnviedField(varName: 'firebaseOptionAndroidProjectId', defaultValue: '')
  final String firebaseOptionAndroidProjectId =
      _Environment.firebaseOptionAndroidProjectId;
  @EnviedField(varName: 'firebaseOptionAndroidStorageBucket', defaultValue: '')
  final String firebaseOptionAndroidStorageBucket =
      _Environment.firebaseOptionAndroidStorageBucket;

  @override
  @EnviedField(varName: 'firebaseOptionIosApiKey', defaultValue: '')
  final String firebaseOptionIosApiKey = _Environment.firebaseOptionIosApiKey;
  @override
  @EnviedField(varName: 'firebaseOptionIosAppId', defaultValue: '')
  final String firebaseOptionIosAppId = _Environment.firebaseOptionIosAppId;
  @EnviedField(varName: 'firebaseOptionIosMessagingSenderId', defaultValue: '')
  final String firebaseOptionIosMessagingSenderId =
      _Environment.firebaseOptionIosMessagingSenderId;
  @override
  @EnviedField(varName: 'firebaseOptionIosProjectId', defaultValue: '')
  final String firebaseOptionIosProjectId =
      _Environment.firebaseOptionIosProjectId;
  @EnviedField(varName: 'firebaseOptionIosStorageBucket', defaultValue: '')
  final String firebaseOptionIosStorageBucket =
      _Environment.firebaseOptionIosStorageBucket;

  @override
  @EnviedField(varName: 'raspAndroidPackageName', defaultValue: '')
  final String raspAndroidPackageName = _Environment.raspAndroidPackageName;

  @override
  @EnviedField(varName: 'raspAndroidCertHashes', defaultValue: '')
  final String raspAndroidCertHashes = _Environment.raspAndroidCertHashes;

  @override
  @EnviedField(varName: 'raspIosBundleIds', defaultValue: '')
  final String raspIosBundleIds = _Environment.raspIosBundleIds;

  @override
  @EnviedField(varName: 'raspIosTeamId', defaultValue: '')
  final String raspIosTeamId = _Environment.raspIosTeamId;

  @override
  @EnviedField(varName: 'raspWatcherMail', defaultValue: '')
  final String raspWatcherMail = _Environment.raspWatcherMail;

  @override
  Flavor get flavor => env.getFlavorFromString();

  @override
  AppSetting toAppSetting() => AppSetting(
    cloudFrontUrl: cloudFrontUrl,
    numberFileAttach: numberFileAttach,
    totalFileLengthAttach: totalFileLengthAttach,
  );

  @override
  String toString() =>
      'Environment(flavor: $flavor, appName: $appName, apiUrl: $apiUrl)';
}
