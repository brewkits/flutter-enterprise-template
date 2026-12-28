import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:core_network/interceptor/offline_write_interceptor.dart';
import 'package:core_network/outbox_notice.dart';
import 'package:core_storage/database/app_database.dart';
import 'package:core_storage/database/daos/outbox_dao.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockOutboxDao extends Mock implements OutboxDao {}
class MockConnectivity extends Mock implements Connectivity {}
class MockRequestInterceptorHandler extends Mock implements RequestInterceptorHandler {}
class MockErrorInterceptorHandler extends Mock implements ErrorInterceptorHandler {}

class FakeResponse extends Fake implements Response<dynamic> {}
class FakeDioException extends Fake implements DioException {}
class FakeRequestOptions extends Fake implements RequestOptions {}

void main() {
  setUpAll(() {
    registerFallbackValue(FakeResponse());
    registerFallbackValue(FakeDioException());
    registerFallbackValue(FakeRequestOptions());
    registerFallbackValue(const OutboxItemsCompanion());
  });

  group('OfflineWriteInterceptor', () {
    late MockOutboxDao mockOutboxDao;
    late MockConnectivity mockConnectivity;
    late OfflineWriteInterceptor interceptor;

    setUp(() {
      mockOutboxDao = MockOutboxDao();
      mockConnectivity = MockConnectivity();
      interceptor = OfflineWriteInterceptor(
        outboxDao: mockOutboxDao,
        connectivity: mockConnectivity,
      );
    });

    test('onRequest - does nothing for GET requests even if offline_write is true', () async {
      final options = RequestOptions(
        path: '/test',
        method: 'GET',
        extra: {'offline_write': true},
      );
      final handler = MockRequestInterceptorHandler();
      when(() => mockConnectivity.checkConnectivity())
          .thenAnswer((_) async => [ConnectivityResult.none]);

      await interceptor.onRequest(options, handler);

      verifyNever(() => mockOutboxDao.insertItem(any()));
      verify(() => handler.next(options)).called(1);
    });

    test('onRequest - does nothing for POST requests if offline_write is false', () async {
      final options = RequestOptions(
        path: '/test',
        method: 'POST',
        extra: {'offline_write': false},
      );
      final handler = MockRequestInterceptorHandler();
      when(() => mockConnectivity.checkConnectivity())
          .thenAnswer((_) async => [ConnectivityResult.none]);

      await interceptor.onRequest(options, handler);

      verifyNever(() => mockOutboxDao.insertItem(any()));
      verify(() => handler.next(options)).called(1);
    });

    test('onRequest - intercepts and queues POST request proactively when completely offline', () async {
      final options = RequestOptions(
        path: '/test',
        method: 'POST',
        data: {'name': 'test'},
        extra: {'offline_write': true},
      );
      final handler = MockRequestInterceptorHandler();
      when(() => mockConnectivity.checkConnectivity())
          .thenAnswer((_) async => [ConnectivityResult.none]);
      when(() => mockOutboxDao.insertItem(any())).thenAnswer((_) async => 1);

      // Captured response
      Response<dynamic>? resolvedResponse;
      when(() => handler.resolve(any())).thenAnswer((invocation) {
        resolvedResponse = invocation.positionalArguments[0] as Response<dynamic>;
      });

      await interceptor.onRequest(options, handler);

      verify(() => mockOutboxDao.insertItem(any())).called(1);
      expect(resolvedResponse, isNotNull);
      expect(resolvedResponse?.statusCode, HttpStatus.accepted); // 202
      final resData = resolvedResponse?.data as Map<String, dynamic>?;
      expect(resData?['status'], 'queued_offline');
    });

    test('onError - intercepts and queues POST request reactively when timeout occurs', () async {
      final options = RequestOptions(
        path: '/test',
        method: 'POST',
        data: {'name': 'test'},
        extra: {'offline_write': true},
      );
      final err = DioException(
        requestOptions: options,
        type: DioExceptionType.connectionTimeout,
        error: 'Timeout error',
      );
      final handler = MockErrorInterceptorHandler();
      when(() => mockOutboxDao.insertItem(any())).thenAnswer((_) async => 1);

      Response<dynamic>? resolvedResponse;
      when(() => handler.resolve(any())).thenAnswer((invocation) {
        resolvedResponse = invocation.positionalArguments[0] as Response<dynamic>;
      });

      await interceptor.onError(err, handler);

      verify(() => mockOutboxDao.insertItem(any())).called(1);
      expect(resolvedResponse, isNotNull);
      expect(resolvedResponse?.statusCode, HttpStatus.accepted); // 202
      final resData = resolvedResponse?.data as Map<String, dynamic>?;
      expect(resData?['status'], 'queued_offline');
    });

    test('onError - does not queue when error status code is client error (400)', () async {
      final options = RequestOptions(
        path: '/test',
        method: 'POST',
        extra: {'offline_write': true},
      );
      final err = DioException(
        requestOptions: options,
        response: Response(
          requestOptions: options,
          statusCode: HttpStatus.badRequest, // 400
        ),
      );
      final handler = MockErrorInterceptorHandler();

      await interceptor.onError(err, handler);

      verifyNever(() => mockOutboxDao.insertItem(any()));
      verify(() => handler.next(err)).called(1);
    });

    group('what is stored for replay', () {
      Future<OutboxItemsCompanion> queueOffline(RequestOptions options) async {
        when(() => mockConnectivity.checkConnectivity())
            .thenAnswer((_) async => [ConnectivityResult.none]);
        when(() => mockOutboxDao.insertItem(any())).thenAnswer((_) async => 1);
        await interceptor.onRequest(options, MockRequestInterceptorHandler());
        return verify(() => mockOutboxDao.insertItem(captureAny())).captured.single
            as OutboxItemsCompanion;
      }

      test('query parameters are stored', () async {
        final item = await queueOffline(RequestOptions(
          path: '/v1/notes',
          method: 'POST',
          data: {'text': 'hi'},
          queryParameters: {'draft': true, 'at': DateTime.utc(2026, 12, 19)},
          extra: {'offline_write': true},
        ));

        expect(jsonDecode(item.queryParameters.value!), {
          'draft': true,
          'at': '2026-12-19 00:00:00.000Z',
        });
      });

      test('caller headers are stored; credentials and per-request headers are not', () async {
        final item = await queueOffline(RequestOptions(
          path: '/v1/notes',
          method: 'POST',
          data: {'text': 'hi'},
          headers: {
            'X-Tenant': 'a1',
            'Authorization': 'Bearer secret',
            'x-api-key': 'k',
            'X-Signature': 's',
            'X-Idempotency-Key': 'idem',
          },
          extra: {'offline_write': true},
        ));

        final headers = jsonDecode(item.headers.value!) as Map<String, dynamic>;
        expect(headers['X-Tenant'], 'a1');
        for (final secret in ['Authorization', 'x-api-key', 'X-Signature', 'X-Idempotency-Key']) {
          expect(headers.containsKey(secret), isFalse, reason: secret);
        }
      });

      test('a body that cannot be stored lets the request continue instead of crashing', () async {
        when(() => mockConnectivity.checkConnectivity())
            .thenAnswer((_) async => [ConnectivityResult.none]);
        final options = RequestOptions(
          path: '/v1/upload',
          method: 'POST',
          data: Object(), // not JSON-encodable, like a multipart form
          extra: {'offline_write': true},
        );
        final handler = MockRequestInterceptorHandler();

        await interceptor.onRequest(options, handler);

        verify(() => handler.next(options)).called(1);
        verifyNever(() => mockOutboxDao.insertItem(any()));
      });

      test('the queued response is marked so the data layer can report it (M7)', () async {
        when(() => mockConnectivity.checkConnectivity())
            .thenAnswer((_) async => [ConnectivityResult.none]);
        when(() => mockOutboxDao.insertItem(any())).thenAnswer((_) async => 1);
        final handler = MockRequestInterceptorHandler();

        await interceptor.onRequest(
          RequestOptions(path: '/v1/notes', method: 'POST', data: {'a': 1}, extra: {'offline_write': true}),
          handler,
        );

        final response = verify(() => handler.resolve(captureAny())).captured.single as Response<dynamic>;
        expect(response.statusCode, HttpStatus.accepted);
        expect(response.extra[OfflineWriteInterceptor.queuedOfflineExtra], isTrue);
        expect(response.extra['idempotency_key'], isA<String>());
      });
    
    group('dependency groups', () {
      const group = OfflineWriteInterceptor.groupExtra;

      test('the group is stored with the queued request', () async {
        when(() => mockConnectivity.checkConnectivity())
            .thenAnswer((_) async => [ConnectivityResult.none]);
        when(() => mockOutboxDao.insertItem(any())).thenAnswer((_) async => 1);

        await interceptor.onRequest(
          RequestOptions(
            path: '/v1/shop/orders',
            method: 'POST',
            data: {'a': 1},
            extra: {'offline_write': true, group: 'order-1'},
          ),
          MockRequestInterceptorHandler(),
        );

        final item = verify(() => mockOutboxDao.insertItem(captureAny())).captured.single
            as OutboxItemsCompanion;
        expect(item.groupKey.value, 'order-1');
      });

      test('a notice is stored with the queued request (ADR-012)', () async {
        when(() => mockConnectivity.checkConnectivity())
            .thenAnswer((_) async => [ConnectivityResult.none]);
        when(() => mockOutboxDao.insertItem(any())).thenAnswer((_) async => 1);

        await interceptor.onRequest(
          RequestOptions(
            path: '/v1/shop/shifts/7/close',
            method: 'POST',
            data: {'a': 1},
            extra: {
              'offline_write': true,
              OfflineWriteInterceptor.noticeExtra: const OutboxNotice(
                title: 'Shift closed',
                body: 'Sent',
                deepLink: '/quay/shift/7',
              ),
            },
          ),
          MockRequestInterceptorHandler(),
        );

        final item = verify(() => mockOutboxDao.insertItem(captureAny())).captured.single
            as OutboxItemsCompanion;
        expect(OutboxNotice.tryDecode(item.notice.value)!.deepLink, '/quay/shift/7');
      });

      test('online, a request whose group still has queued rows waits behind them', () async {
        when(() => mockConnectivity.checkConnectivity())
            .thenAnswer((_) async => [ConnectivityResult.wifi]);
        when(() => mockOutboxDao.hasOpenInGroup('order-1')).thenAnswer((_) async => true);
        when(() => mockOutboxDao.insertItem(any())).thenAnswer((_) async => 1);
        final handler = MockRequestInterceptorHandler();

        await interceptor.onRequest(
          RequestOptions(
            path: '/v1/shop/orders/1/pay',
            method: 'POST',
            data: {'a': 1},
            extra: {'offline_write': true, group: 'order-1'},
          ),
          handler,
        );

        verify(() => mockOutboxDao.insertItem(any())).called(1);
        final response = verify(() => handler.resolve(captureAny())).captured.single as Response<dynamic>;
        expect(response.statusMessage, 'Queued Behind Group');
        verifyNever(() => handler.next(any()));
      });

      test('online, outbox_always queues the request behind the outbox', () async {
        when(() => mockConnectivity.checkConnectivity())
            .thenAnswer((_) async => [ConnectivityResult.wifi]);
        when(() => mockOutboxDao.insertItem(any())).thenAnswer((_) async => 1);
        final handler = MockRequestInterceptorHandler();

        await interceptor.onRequest(
          RequestOptions(
            path: '/v1/shop/shifts/7/close',
            method: 'POST',
            data: {'a': 1},
            extra: {'offline_write': true, OfflineWriteInterceptor.alwaysQueueExtra: true},
          ),
          handler,
        );

        verify(() => mockOutboxDao.insertItem(any())).called(1);
        final response = verify(() => handler.resolve(captureAny())).captured.single as Response<dynamic>;
        expect(response.statusMessage, 'Queued Behind Outbox');
        verifyNever(() => handler.next(any()));
      });

      test('online, a request whose group is empty is sent at once', () async {
        when(() => mockConnectivity.checkConnectivity())
            .thenAnswer((_) async => [ConnectivityResult.wifi]);
        when(() => mockOutboxDao.hasOpenInGroup('order-1')).thenAnswer((_) async => false);
        final handler = MockRequestInterceptorHandler();

        await interceptor.onRequest(
          RequestOptions(
            path: '/v1/shop/orders/1/pay',
            method: 'POST',
            extra: {'offline_write': true, group: 'order-1'},
          ),
          handler,
        );

        verify(() => handler.next(any())).called(1);
        verifyNever(() => mockOutboxDao.insertItem(any()));
      });
    });
});
  });
}
