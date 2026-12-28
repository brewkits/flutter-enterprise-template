import 'package:injectable/injectable.dart';

/// Where analytics events go. The base registers [NoopAnalyticsService];
/// `flutter_base_firebase` registers Firebase Analytics, and an app can
/// register its own with `AppExtensions.overrideDependencies`.
abstract class IAnalyticsService {
  Future<void> logEvent({
    required String name,
    Map<String, Object>? parameters,
  });

  Future<void> setCurrentScreen({
    required String screenName,
    String? screenClassOverride,
  });

  /// Sets the signed-in user's id, or clears it with null.
  Future<void> setUserId(String? id) async {}
}

/// Sends events nowhere: the base default when no analytics integration is
/// added.
@LazySingleton(as: IAnalyticsService)
class NoopAnalyticsService extends IAnalyticsService {
  @override
  Future<void> logEvent({required String name, Map<String, Object>? parameters}) async {}

  @override
  Future<void> setCurrentScreen({required String screenName, String? screenClassOverride}) async {}
}
