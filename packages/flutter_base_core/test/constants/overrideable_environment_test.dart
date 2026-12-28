import 'package:core_domain/domain/app_setting.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_core/constants/overrideable_environment.dart';
import 'package:flutter_test/flutter_test.dart';

class _Base extends Fake implements IEnvironment {
  final setting = AppSetting(numberFileAttach: 4);

  @override
  Flavor get flavor => Flavor.staging;
  @override
  String get apiUrl => 'https://base';
  @override
  String get appName => 'appName';
  @override
  String get xApiKey => 'xApiKey';
  @override
  String get cloudFrontUrl => 'cloudFrontUrl';
  @override
  String get firebaseOptionAndroidApiKey => 'androidApiKey';
  @override
  String get firebaseOptionAndroidAppId => 'androidAppId';
  @override
  String get firebaseOptionAndroidProjectId => 'androidProjectId';
  @override
  String get firebaseOptionIosApiKey => 'iosApiKey';
  @override
  String get firebaseOptionIosAppId => 'iosAppId';
  @override
  String get firebaseOptionIosProjectId => 'iosProjectId';
  @override
  String get raspAndroidPackageName => 'raspPackage';
  @override
  String get raspAndroidCertHashes => 'raspHashes';
  @override
  String get raspIosBundleIds => 'raspBundles';
  @override
  String get raspIosTeamId => 'raspTeam';
  @override
  String get raspWatcherMail => 'raspMail';
  @override
  AppSetting toAppSetting() => setting;
}

void main() {
  test('only the API address changes', () {
    final base = _Base();
    final env = OverrideableEnvironment(base: base, overrideApiUrl: 'https://qa');
    expect(env.apiUrl, 'https://qa');
    List<Object> rest(IEnvironment e) => [
      e.flavor, e.appName, e.xApiKey, e.cloudFrontUrl,
      e.firebaseOptionAndroidApiKey, e.firebaseOptionAndroidAppId, e.firebaseOptionAndroidProjectId,
      e.firebaseOptionIosApiKey, e.firebaseOptionIosAppId, e.firebaseOptionIosProjectId,
      e.raspAndroidPackageName, e.raspAndroidCertHashes, e.raspIosBundleIds, e.raspIosTeamId, e.raspWatcherMail,
      e.toAppSetting(),
    ];
    expect(rest(env), rest(base));
    expect('$env', contains('https://qa'));
  });
}
