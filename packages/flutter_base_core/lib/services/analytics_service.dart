import 'package:flutter_base_core/infrastructure/analytics/analytics_taxonomy.dart';
import 'package:flutter_base_core/infrastructure/analytics/i_analytics_service.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:injectable/injectable.dart';

/// Typed analytics events on top of [IAnalyticsService].
///
/// Which backend receives them depends on the app: the base registers a
/// no-op [IAnalyticsService]; `flutter_base_firebase` replaces it with
/// Firebase Analytics, and an app can register its own through
/// `AppExtensions.overrideDependencies`.
///
/// ```dart
/// di.get<AnalyticsService>().logLogin(method: 'email');
/// di.get<AnalyticsService>().logScreenView(screenName: 'home');
/// ```
@lazySingleton
class AnalyticsService {
  AnalyticsService(this._analytics);

  final IAnalyticsService _analytics;

  Future<void> logScreenView({required String screenName}) =>
      _safeLog(() => _analytics.setCurrentScreen(screenName: screenName), eventName: 'screen_view[$screenName]');

  Future<void> logLogin({String method = 'email'}) =>
      _safeLog(() => _analytics.logEvent(name: 'login', parameters: {'method': method}), eventName: 'login');

  Future<void> logLogout() => _safeLog(() => _analytics.logEvent(name: 'logout'), eventName: 'logout');

  /// Logs a feature-specific event. [name] follows the analytics naming
  /// rules: at most 40 characters, snake_case, no `firebase_`, `google_` or
  /// `ga_` prefix. Prefer [logTaxonomyEvent] for events in [AnalyticsEvent].
  Future<void> logFeatureEvent(String name, {Map<String, Object>? params}) =>
      _safeLog(() => _analytics.logEvent(name: name, parameters: params), eventName: name);

  /// Logs an event from the compile-time-safe [AnalyticsEvent] taxonomy.
  Future<void> logTaxonomyEvent(AnalyticsEvent event, {Map<String, Object>? params}) =>
      logFeatureEvent(event.eventName, params: params);

  Future<void> setUserId(String userId) => _safeLog(() => _analytics.setUserId(userId), eventName: 'setUserId');

  Future<void> clearUserId() => _safeLog(() => _analytics.setUserId(null), eventName: 'clearUserId');

  Future<void> _safeLog(Future<void> Function() action, {required String eventName}) async {
    try {
      await action();
    } on Object catch (e, stack) {
      // Analytics failures must never crash the app.
      Log.e('AnalyticsService: failed to log "$eventName"', error: e, stackTrace: stack);
    }
  }
}
