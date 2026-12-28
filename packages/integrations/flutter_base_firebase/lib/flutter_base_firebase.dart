/// Firebase for an app on flutter_base: Crashlytics, Analytics,
/// Performance, Cloud Messaging with local notifications, and Remote Config
/// feature flags. Add it with
/// `AppExtensions(integrations: [FirebaseIntegration()])`.
library;

import 'package:core_domain/privacy/telemetry_consent.dart';
import 'package:core_domain/services/i_feature_toggle_service.dart';
import 'package:core_domain/services/i_performance_service.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_performance/firebase_performance.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_base_core/app/core_global.dart';
import 'package:flutter_base_core/constants/environment_validator.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_core/infrastructure/analytics/i_analytics_service.dart';
import 'package:flutter_base_core/logger/log_tree.dart';
import 'package:flutter_base_core/logger/pii_sanitizer.dart';
import 'package:flutter_base_core/network/outbox_notice.dart';
import 'package:flutter_base_core/services/push_notification_service.dart';
import 'package:flutter_base_firebase/src/crashlytics_log_tree.dart';
import 'package:flutter_base_firebase/src/firebase_analytics_service.dart';
import 'package:flutter_base_firebase/src/firebase_feature_toggle_service.dart';
import 'package:flutter_base_firebase/src/firebase_performance_service.dart';
import 'package:flutter_base_firebase/src/firebase_push_notification_service.dart';
import 'package:flutter_base_firebase/src/local_notification_notice_sink.dart';
import 'package:flutter_base_runtime/integration.dart';
import 'package:get_it/get_it.dart';

export 'package:flutter_base_firebase/src/crashlytics_log_tree.dart' show CrashlyticsLogTree;

/// Firebase services in place of the base's no-op ones. Each part can be
/// turned off; the native config (`google-services.json`,
/// `GoogleService-Info.plist`) must be in the app.
class FirebaseIntegration extends FlutterBaseIntegration {
  const FirebaseIntegration({
    this.crashlytics = true,
    this.analytics = true,
    this.performance = true,
    this.push = true,
    this.remoteConfig = true,
  });

  /// Uncaught errors and warning/error logs to Crashlytics.
  final bool crashlytics;

  /// Events and screen views to Google Analytics.
  final bool analytics;

  /// Traces to Firebase Performance.
  final bool performance;

  /// Push with Cloud Messaging; local notifications for foreground pushes
  /// and outbox delivery notices.
  final bool push;

  /// Feature flags from Remote Config, with local overrides.
  final bool remoteConfig;

  @override
  String get name => 'Firebase';

  /// Crashlytics sends crash reports; Analytics and Performance send usage
  /// data, both under [ConsentPurpose.analytics].
  @override
  Set<ConsentPurpose> get consentPurposes => {
    if (crashlytics) ConsentPurpose.crashReports,
    if (analytics || performance) ConsentPurpose.analytics,
  };

  /// Turns the SDKs' own collection on or off: native crashes, automatic
  /// events, screen views from the navigator observer and network traces
  /// never pass through the base. The SDKs keep the setting across
  /// launches; the app's native config turns collection off before the
  /// first answer (see doc/guides/privacy_consent.md).
  @override
  Future<void> applyConsent(TelemetryConsent consent) async {
    if (crashlytics) {
      await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(
        consent.allows(ConsentPurpose.crashReports) && !kDebugMode,
      );
    }
    final usage = consent.allows(ConsentPurpose.analytics);
    if (analytics) await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(usage);
    if (performance) await FirebasePerformance.instance.setPerformanceCollectionEnabled(usage);
  }

  @override
  void validateEnvironment(IEnvironment environment) => EnvironmentValidator.validateFirebase(environment);

  @override
  Future<void> initialize(IEnvironment environment) async {
    await Firebase.initializeApp();
  }

  @override
  Future<void> initializeInBackground() => Firebase.initializeApp();

  @override
  List<LogTree> logTrees({required bool background}) => [if (crashlytics) CrashlyticsLogTree()];

  @override
  Future<void> registerDependencies(GetIt di) async {
    if (analytics) di.registerLazySingleton<IAnalyticsService>(FirebaseAnalyticsService.new);
    if (performance) di.registerLazySingleton<IPerformanceService>(FirebasePerformanceService.new);
    if (push) {
      di
        ..registerLazySingleton<IPushNotificationService>(FirebasePushNotificationService.new)
        ..registerLazySingleton<IOutboxNoticeSink>(LocalNotificationNoticeSink.new);
    }
    if (remoteConfig) {
      di.registerLazySingleton<IFeatureToggleService>(() => FirebaseRemoteConfigToggleService(di<LocalStorage>()));
    }
  }

  @override
  void recordError(Object error, StackTrace stack, {required bool fatal}) {
    if (crashlytics) FirebaseCrashlytics.instance.recordError(PiiSanitizer.sanitizeError(error), stack, fatal: fatal);
  }

  /// Crashlytics has no feedback API: the text goes into the log that is
  /// sent with the next report.
  @override
  Future<void> recordUserFeedback(String message) async {
    if (crashlytics) await FirebaseCrashlytics.instance.log('User feedback: $message');
  }

  @override
  void recordFlutterError(FlutterErrorDetails details) {
    if (crashlytics) FirebaseCrashlytics.instance.recordFlutterError(details);
  }

  @override
  List<NavigatorObserver> get navigatorObservers =>
      [if (analytics) FirebaseAnalyticsObserver(analytics: FirebaseAnalytics.instance)];

  @override
  Future<void> onStarted(GetIt di) async {
    if (crashlytics && !kDebugMode) {
      await FirebaseCrashlytics.instance.setCustomKey('flavor', environment.flavor.name);
    }
  }
}
