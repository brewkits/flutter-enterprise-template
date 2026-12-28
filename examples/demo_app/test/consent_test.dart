import 'package:core_network_api/i_rest_client.dart';
import 'package:flutter_base_core/app/core_global.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_core/infrastructure/analytics/i_analytics_service.dart';
import 'package:flutter_base_demo_app/demo_extensions.dart';
import 'package:flutter_base_runtime/app_extensions.dart';
import 'package:flutter_base_runtime/privacy/consent_gated_analytics_service.dart';
import 'package:flutter_base_testing/flutter_base_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

class _Env extends Fake implements IEnvironment {
  _Env(this.flavor);

  @override
  final Flavor flavor;
}

/// The consent sheet asks about something real: the demo's analytics, which
/// the base only sends while the user allows them.
void main() {
  Future<IAnalyticsService> analyticsFor(Flavor flavor) async {
    environment = _Env(flavor);
    final di = GetIt.asNewInstance()
      ..registerLazySingleton<IAnalyticsService>(NoopAnalyticsService.new)
      ..registerLazySingleton<IRestClient>(() => StubRestClient.json(const {}));
    await demoExtensions.applyOverridesTo(di);
    return di.get<IAnalyticsService>();
  }

  test('the user is asked about analytics', () {
    expect(demoExtensions.consentPurposes, contains(ConsentPurpose.analytics));
  });

  test('non-production: analytics go to the mock server, behind the consent gate', () async {
    final analytics = await analyticsFor(Flavor.staging);
    expect(analytics, isA<ConsentGatedAnalyticsService>());
    expect((analytics as ConsentGatedAnalyticsService).inner, isNot(isA<NoopAnalyticsService>()));
  });

  test('production: nothing is sent anywhere', () async {
    final analytics = await analyticsFor(Flavor.production);
    expect((analytics as ConsentGatedAnalyticsService).inner, isA<NoopAnalyticsService>());
  });
}
