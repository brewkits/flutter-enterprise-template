import 'package:core_domain/services/i_feature_toggle_service.dart';
import 'package:core_domain/services/i_performance_service.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:flutter_base_core/infrastructure/analytics/i_analytics_service.dart';
import 'package:flutter_base_core/network/outbox_notice.dart';
import 'package:flutter_base_core/services/push_notification_service.dart';
import 'package:flutter_base_firebase/flutter_base_firebase.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:mocktail/mocktail.dart';

class _Storage extends Mock implements LocalStorage {}

void main() {
  late GetIt di;

  setUp(() => di = GetIt.asNewInstance()..registerSingleton<LocalStorage>(_Storage()));

  test('registers every Firebase service by default', () async {
    await const FirebaseIntegration().registerDependencies(di);

    expect(di.isRegistered<IAnalyticsService>(), isTrue);
    expect(di.isRegistered<IPerformanceService>(), isTrue);
    expect(di.isRegistered<IPushNotificationService>(), isTrue);
    expect(di.isRegistered<IOutboxNoticeSink>(), isTrue);
    expect(di.isRegistered<IFeatureToggleService>(), isTrue);
  });

  test('a part that is turned off keeps the base service', () async {
    await const FirebaseIntegration(analytics: false, push: false, remoteConfig: false, performance: false)
        .registerDependencies(di);

    expect(di.isRegistered<IAnalyticsService>(), isFalse);
    expect(di.isRegistered<IPushNotificationService>(), isFalse);
    expect(di.isRegistered<IFeatureToggleService>(), isFalse);
    expect(di.isRegistered<IPerformanceService>(), isFalse);
  });

  test('plants the Crashlytics tree only when Crashlytics is on', () {
    expect(const FirebaseIntegration().logTrees(background: false).single, isA<CrashlyticsLogTree>());
    expect(const FirebaseIntegration(crashlytics: false).logTrees(background: false), isEmpty);
  });
}
