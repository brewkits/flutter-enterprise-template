import 'package:flutter_base_lints/flutter_base_lints.dart';
import 'package:test/test.dart';

void main() {
  test('feature packages are checked, the core is not', () {
    expect(isFeaturePackage('feature_home'), isTrue);
    expect(isFeaturePackage('feature_auth_api'), isTrue);
    expect(isFeaturePackage('feature_pos'), isTrue);
    expect(isFeaturePackage('flutter_base_core'), isFalse);
    expect(isFeaturePackage('core_network_api'), isFalse);
    expect(isFeaturePackage(null), isFalse);
  });

  test('the raw Dio calls and their owners', () {
    expect(rawDioMethods, containsAll(<String>['getDio', 'getDioForDownload']));
    expect(restClientTypes, containsAll(<String>['IRestClient', 'RestClient']));
  });
}
