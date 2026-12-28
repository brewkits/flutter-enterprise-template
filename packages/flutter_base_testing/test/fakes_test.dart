import 'package:core_domain/storage/storage_key.dart';
import 'package:dio/dio.dart';
import 'package:flutter_base_core/services/analytics_service.dart';
import 'package:flutter_base_testing/flutter_base_testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('InMemoryLocalStorage reads back what it wrote, by type', () async {
    final storage = InMemoryLocalStorage();
    await storage.write(StorageKey.userInfo, 'alice');

    expect(await storage.read<String>(StorageKey.userInfo), 'alice');
    expect(await storage.read<int>(StorageKey.userInfo), isNull);

    await storage.clearAll();
    expect(storage.values, isEmpty);
  });

  test('FakeConnectivity reports and streams the state a test sets', () async {
    final connectivity = FakeConnectivity();
    final next = connectivity.onConnectivityChanged.first;

    connectivity.setOnline(online: false);

    expect((await next).single.name, 'none');
    expect((await connectivity.checkConnectivity()).single.name, 'none');
  });

  test('StubRestClient answers known paths and records requests', () async {
    final client = StubRestClient.json({'/v1/items': {'data': [1, 2]}});
    final dio = client.getDio();

    final ok = await dio.get<dynamic>('/v1/items');
    expect(ok.data, {'data': [1, 2]});
    await expectLater(dio.get<dynamic>('/v1/other'), throwsA(isA<DioException>()));
    expect(client.requests.map((r) => r.path), ['/v1/items', '/v1/other']);
  });

  test('RecordingAnalyticsService records typed events from AnalyticsService', () async {
    final recording = RecordingAnalyticsService();
    final analytics = AnalyticsService(recording);

    await analytics.logLogin();
    await analytics.setUserId('u1');

    expect(recording.events, ['login']);
    expect(recording.userId, 'u1');
  });
}
