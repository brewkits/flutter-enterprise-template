import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:core_network/interceptor/offline_cache_interceptor.dart';
import 'package:core_network_api/base_remote_data_source.dart' show kOfflineCacheExtra;
import 'package:core_storage/database/daos/api_cache_dao.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockApiCacheDao extends Mock implements ApiCacheDao {}

class MockConnectivity extends Mock implements Connectivity {}

class MockRequestInterceptorHandler extends Mock
    implements RequestInterceptorHandler {}

class MockResponseInterceptorHandler extends Mock
    implements ResponseInterceptorHandler {}

class MockErrorInterceptorHandler extends Mock
    implements ErrorInterceptorHandler {}

void main() {
  group('OfflineCacheInterceptor', () {
    late MockApiCacheDao mockApiCacheDao;
    late MockConnectivity mockConnectivity;
    late MockRequestInterceptorHandler mockReqHandler;
    late MockResponseInterceptorHandler mockResHandler;
    late MockErrorInterceptorHandler mockErrHandler;
    late OfflineCacheInterceptor interceptor;

    setUp(() {
      mockApiCacheDao = MockApiCacheDao();
      mockConnectivity = MockConnectivity();
      mockReqHandler = MockRequestInterceptorHandler();
      mockResHandler = MockResponseInterceptorHandler();
      mockErrHandler = MockErrorInterceptorHandler();
      interceptor = OfflineCacheInterceptor(
        apiCacheDao: mockApiCacheDao,
        connectivity: mockConnectivity,
      );

      registerFallbackValue(Response<dynamic>(requestOptions: RequestOptions()));
      registerFallbackValue(RequestOptions());
      registerFallbackValue(DioException(requestOptions: RequestOptions()));
    });

    test('should cache successful GET responses', () async {
      when(
        () => mockApiCacheDao.put(any(), any()),
      ).thenAnswer((_) async {});

      final options = RequestOptions(
        method: 'GET',
        path: '/users',
        extra: {kOfflineCacheExtra: true},
        queryParameters: {'id': '123'},
      );
      final response = Response<dynamic>(
        requestOptions: options,
        statusCode: 200,
        data: {'name': 'Alice'},
      );

      await interceptor.onResponse(response, mockResHandler);

      verify(() => mockResHandler.next(response)).called(1);

      final key = interceptor.buildCacheKey(options);
      final captured = verify(
        () => mockApiCacheDao.put(key, captureAny()),
      ).captured;
      expect(jsonDecode(captured.first as String), {'name': 'Alice'});
    });

    test('does not store a GET that did not opt in', () async {
      final options = RequestOptions(method: 'GET', path: '/users/me');
      final response = Response<dynamic>(
        requestOptions: options,
        statusCode: 200,
        data: {'email': 'alice@example.com'},
      );

      await interceptor.onResponse(response, mockResHandler);

      verify(() => mockResHandler.next(response)).called(1);
      verifyNever(() => mockApiCacheDao.put(any(), any()));
    });

    test('should resolve from cache when offline and GET cache exists', () async {
      when(
        () => mockConnectivity.checkConnectivity(),
      ).thenAnswer((_) async => [ConnectivityResult.none]);

      final options = RequestOptions(
        method: 'GET',
        path: '/users',
        extra: {kOfflineCacheExtra: true},
        queryParameters: {'id': '123'},
      );

      final key = interceptor.buildCacheKey(options);
      when(
        () => mockApiCacheDao.get(key, maxAge: any(named: 'maxAge')),
      ).thenAnswer((_) async => jsonEncode({'name': 'Alice'}));

      await interceptor.onRequest(options, mockReqHandler);

      final captured = verify(
        () => mockReqHandler.resolve(captureAny()),
      ).captured;
      final resolvedResponse = captured.first as Response;

      expect(resolvedResponse.statusCode, 200);
      expect(resolvedResponse.data, {'name': 'Alice'});
      verifyNever(() => mockReqHandler.next(any()));
    });

    test('should fall back to cache when online GET fails due to network error', () async {
      final options = RequestOptions(
        method: 'GET',
        path: '/users',
        extra: {kOfflineCacheExtra: true},
        queryParameters: {'id': '123'},
      );

      final key = interceptor.buildCacheKey(options);
      when(
        () => mockApiCacheDao.get(key, maxAge: any(named: 'maxAge')),
      ).thenAnswer((_) async => jsonEncode({'name': 'Alice'}));

      final err = DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      );

      await interceptor.onError(err, mockErrHandler);

      final captured = verify(
        () => mockErrHandler.resolve(captureAny()),
      ).captured;
      final resolvedResponse = captured.first as Response;

      expect(resolvedResponse.statusCode, 200);
      expect(resolvedResponse.data, {'name': 'Alice'});
      verifyNever(() => mockErrHandler.next(any()));
    });

    test('should ignore non-GET requests', () async {
      when(
        () => mockConnectivity.checkConnectivity(),
      ).thenAnswer((_) async => [ConnectivityResult.none]);

      final options = RequestOptions(
        method: 'POST',
        path: '/users',
        extra: {kOfflineCacheExtra: true},
      );

      await interceptor.onRequest(options, mockReqHandler);

      verify(() => mockReqHandler.next(options)).called(1);
      verifyNever(() => mockReqHandler.resolve(any()));
      verifyNever(() => mockApiCacheDao.get(any(), maxAge: any(named: 'maxAge')));
    });

    test('should bypass caching when extra no-cache is true', () async {
      when(
        () => mockConnectivity.checkConnectivity(),
      ).thenAnswer((_) async => [ConnectivityResult.none]);

      final options = RequestOptions(
        method: 'GET',
        path: '/users',
        extra: {kOfflineCacheExtra: true, 'no-cache': true},
      );

      await interceptor.onRequest(options, mockReqHandler);

      verify(() => mockReqHandler.next(options)).called(1);
      verifyNever(() => mockReqHandler.resolve(any()));
      verifyNever(() => mockApiCacheDao.get(any(), maxAge: any(named: 'maxAge')));
    });

    test(
      'passes maxCacheAge to ApiCacheDao.get so expired entries are treated '
      'as a miss (not served indefinitely) — a table with no eviction at '
      'all grows unbounded for any endpoint with variable path/query params',
      () async {
        when(
          () => mockConnectivity.checkConnectivity(),
        ).thenAnswer((_) async => [ConnectivityResult.none]);

        final options = RequestOptions(
          method: 'GET',
          path: '/users',
          extra: {kOfflineCacheExtra: true},
        );
        final key = interceptor.buildCacheKey(options);

        // ApiCacheDao.get is itself responsible for the age check — the
        // interceptor's job is just to pass the right maxAge through, which
        // this verifies.
        when(
          () => mockApiCacheDao.get(key, maxAge: OfflineCacheInterceptor.maxCacheAge),
        ).thenAnswer((_) async => null);

        await interceptor.onRequest(options, mockReqHandler);

        verify(
          () => mockApiCacheDao.get(key, maxAge: OfflineCacheInterceptor.maxCacheAge),
        ).called(1);
      },
    );
  });
}
