import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_base_core/infrastructure/analytics/i_analytics_service.dart';

/// [IAnalyticsService] on Firebase Analytics. Registered by `FirebaseIntegration`.
class FirebaseAnalyticsService implements IAnalyticsService {
  FirebaseAnalyticsService([@visibleForTesting FirebaseAnalytics? analytics])
    : _analytics = analytics ?? (_enabled ? FirebaseAnalytics.instance : null);

  static const bool _enabled = bool.fromEnvironment('ENABLE_FIREBASE', defaultValue: true);
  final FirebaseAnalytics? _analytics;

  @override
  Future<void> logEvent({
    required String name,
    Map<String, Object>? parameters,
  }) async {
    if (!_enabled || _analytics == null) return;
    await _analytics.logEvent(name: name, parameters: parameters);
  }

  @override
  Future<void> setCurrentScreen({
    required String screenName,
    String? screenClassOverride,
  }) async {
    if (!_enabled || _analytics == null) return;
    await _analytics.logScreenView(
      screenName: screenName,
      screenClass: screenClassOverride ?? screenName,
    );
  }

  @override
  Future<void> setUserId(String? id) async {
    if (!_enabled || _analytics == null) return;
    await _analytics.setUserId(id: id);
  }
}
