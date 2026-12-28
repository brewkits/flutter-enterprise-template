import 'package:core_domain/privacy/telemetry_consent.dart';
import 'package:flutter_base_core/infrastructure/analytics/i_analytics_service.dart';
import 'package:flutter_base_runtime/integration.dart';

/// Passes analytics calls on to [inner] only while the user allows
/// [ConsentPurpose.analytics]. The base wraps the registered
/// `IAnalyticsService` with it when the app uses analytics, so a feature
/// that logs events needs no consent check of its own. Events from before
/// the choice is known are dropped, not held.
class ConsentGatedAnalyticsService extends IAnalyticsService {
  ConsentGatedAnalyticsService(this.inner, {bool Function()? allowed})
    : _allowed = allowed ?? (() => currentConsent?.allows(ConsentPurpose.analytics) ?? false);

  final IAnalyticsService inner;
  final bool Function() _allowed;

  @override
  Future<void> logEvent({required String name, Map<String, Object>? parameters}) async {
    if (_allowed()) await inner.logEvent(name: name, parameters: parameters);
  }

  @override
  Future<void> setCurrentScreen({required String screenName, String? screenClassOverride}) async {
    if (_allowed()) {
      await inner.setCurrentScreen(screenName: screenName, screenClassOverride: screenClassOverride);
    }
  }

  /// Clearing the user id always goes through, so a sign-out is never kept
  /// from the analytics backend.
  @override
  Future<void> setUserId(String? id) async {
    if (id == null || _allowed()) await inner.setUserId(id);
  }
}
