import 'package:core_network_api/base_remote_data_source.dart' show kOfflineCacheExtra;
import 'package:dio/dio.dart';
import 'package:flutter_base_core/network/interceptor/offline_cache_interceptor.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

/// Regression: the offline cache sat after ConnectivityInterceptor, which
/// rejects offline requests, so a GET cached while online was never served
/// offline. Users got an error after a 2 s wait instead of their saved data.
void main() {
  late ChaosHarness h;

  setUp(() async {
    h = await ChaosHarness.start();
    await h.login();
  });
  tearDown(() async => h.dispose());

  test(
    'a GET cached online is served from cache offline, without the wait',
    () async {
      final online = await h.dio.get<dynamic>('/v1/wallet/accounts', options: _cached);
      expect(online.statusCode, 200);
      expect(online.extra[OfflineCacheInterceptor.fromCacheKey], isNot(true));

      h.connectivity.setOnline(online: false);
      final watch = Stopwatch()..start();
      final offline = await h.dio.get<dynamic>('/v1/wallet/accounts', options: _cached);
      watch.stop();

      expect(offline.statusCode, 200);
      expect(offline.data, online.data);
      expect(offline.extra[OfflineCacheInterceptor.fromCacheKey], isTrue);
      expect(
        watch.elapsed,
        lessThan(const Duration(milliseconds: 1500)),
        reason: 'a cache hit must not wait for the connectivity retry',
      );
    },
  );

  test(
    'offline GET with no cache entry still fails with a connection error',
    () async {
      h.connectivity.setOnline(online: false);
      await expectLater(
        h.dio.get<dynamic>('/v1/wallet/accounts'),
        throwsA(
          isA<DioException>().having(
            (e) => e.type,
            'type',
            DioExceptionType.connectionError,
          ),
        ),
      );
    },
  );

  test('a GET that did not opt in is not stored, so it fails offline', () async {
    await h.dio.get<dynamic>('/v1/wallet/accounts');
    h.connectivity.setOnline(online: false);
    await expectLater(
      h.dio.get<dynamic>('/v1/wallet/accounts'),
      throwsA(isA<DioException>()),
    );
  });

  test('a no-cache GET is not served from cache offline', () async {
    await h.dio.get<dynamic>('/v1/wallet/accounts');
    h.connectivity.setOnline(online: false);
    await expectLater(
      h.dio.get<dynamic>(
        '/v1/wallet/accounts',
        options: Options(extra: {'no-cache': true}),
      ),
      throwsA(isA<DioException>()),
    );
  });
}

final _cached = Options(extra: {kOfflineCacheExtra: true});
