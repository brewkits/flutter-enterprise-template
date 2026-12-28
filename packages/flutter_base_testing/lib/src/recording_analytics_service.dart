import 'package:flutter_base_core/infrastructure/analytics/i_analytics_service.dart';

/// [IAnalyticsService] that records what it is sent.
class RecordingAnalyticsService implements IAnalyticsService {
  /// Event names, in order.
  final List<String> events = [];

  /// Parameters of each event, by position in [events].
  final List<Map<String, Object>?> parameters = [];

  final List<String> screens = [];
  String? userId;

  @override
  Future<void> logEvent({required String name, Map<String, Object>? parameters}) async {
    events.add(name);
    this.parameters.add(parameters);
  }

  @override
  Future<void> setCurrentScreen({required String screenName, String? screenClassOverride}) async =>
      screens.add(screenName);

  @override
  Future<void> setUserId(String? id) async => userId = id;
}
