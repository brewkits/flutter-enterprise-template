import 'package:dio/dio.dart';
import 'package:feature_cockpit/data/mock_server_analytics.dart';
import 'package:flutter_base_testing/flutter_base_testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('events go to the mock server; a user id never does', () async {
    final sent = <RequestOptions>[];
    final dio = Dio(BaseOptions(baseUrl: 'http://mock'))
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (o, h) {
            sent.add(o);
            h.resolve(Response<dynamic>(requestOptions: o, statusCode: 200));
          },
        ),
      );
    final analytics = MockServerAnalytics(StubRestClient.json(const {}), dio: dio);

    await analytics.logEvent(name: 'quay_sale', parameters: {'status': 'paid'});
    await analytics.setCurrentScreen(screenName: 'quay');
    await analytics.setUserId('42');

    expect(sent.map((o) => o.path), ['/__telemetry', '/__telemetry']);
    expect(sent.first.data, {'name': 'quay_sale', 'parameters': {'status': 'paid'}});
    expect(sent.last.data, {'name': 'screen_view', 'parameters': {'screen': 'quay'}});
  });

  test('a server that is down loses the event, never the app', () async {
    final dio = Dio(BaseOptions(baseUrl: 'http://mock'))
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (o, h) => h.reject(DioException(requestOptions: o, type: DioExceptionType.connectionError)),
        ),
      );
    await MockServerAnalytics(StubRestClient.json(const {}), dio: dio).logEvent(name: 'x');
  });
}
