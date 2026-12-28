import 'package:core_network_api/i_rest_client.dart';
import 'package:dio/dio.dart';
import 'package:flutter_base_core/infrastructure/analytics/i_analytics_service.dart';
import 'package:flutter_base_core/utils/log_util.dart';

/// Analytics that go to the mock server (`POST /__telemetry`), so the
/// cockpit can show what left the device. The demo registers it through
/// `AppExtensions.overrideDependencies` in non-production builds; the base
/// wraps it in its consent gate, so nothing is sent until the user allows
/// analytics.
///
/// Its Dio is made on the first event: the base resolves analytics while it
/// sets up, before the REST client knows the API's host.
class MockServerAnalytics extends IAnalyticsService {
  MockServerAnalytics(this._client, {Dio? dio}) : _dio = dio;

  final IRestClient _client;
  Dio? _dio;

  Dio get _http => _dio ??= Dio(
    BaseOptions(
      // The control plane, not the API: a bare Dio on the API's host.
      // ignore: no_direct_dio_in_feature
      baseUrl: _client.getDio().options.baseUrl,
      connectTimeout: const Duration(seconds: 3),
      receiveTimeout: const Duration(seconds: 3),
    ),
  );

  @override
  Future<void> logEvent({required String name, Map<String, Object>? parameters}) async {
    try {
      await _http.post<dynamic>('/__telemetry', data: {'name': name, 'parameters': ?parameters});
    } on Object catch (e) {
      Log.w('MockServerAnalytics: event $name not sent: $e');
    }
  }

  @override
  Future<void> setCurrentScreen({required String screenName, String? screenClassOverride}) =>
      logEvent(name: 'screen_view', parameters: {'screen': screenName});

  /// Never sent: the demo does not tie events to a person.
  @override
  Future<void> setUserId(String? id) async {}
}
