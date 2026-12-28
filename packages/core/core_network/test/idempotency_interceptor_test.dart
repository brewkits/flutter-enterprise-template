import 'package:core_network/interceptor/idempotency_interceptor.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockRequestInterceptorHandler extends Mock
    implements RequestInterceptorHandler {}

void main() {
  group('IdempotencyInterceptor', () {
    late IdempotencyInterceptor interceptor;

    setUp(() {
      interceptor = IdempotencyInterceptor();
    });

    test('adds X-Idempotency-Key header to POST requests', () {
      final options = RequestOptions(path: '/test', method: 'POST');
      final handler = MockRequestInterceptorHandler();

      interceptor.onRequest(options, handler);

      expect(options.headers['X-Idempotency-Key'], isNotNull);
      verify(() => handler.next(options)).called(1);
    });

    test('reuses existing idempotency key on retries', () {
      final options = RequestOptions(
        path: '/test',
        method: 'POST',
        extra: {'idempotency_key': 'existing_key'},
      );
      final handler = MockRequestInterceptorHandler();

      interceptor.onRequest(options, handler);

      expect(options.headers['X-Idempotency-Key'], 'existing_key');
    });

    test('does not add header to GET requests', () {
      final options = RequestOptions(path: '/test', method: 'GET');
      final handler = MockRequestInterceptorHandler();

      interceptor.onRequest(options, handler);

      expect(options.headers['X-Idempotency-Key'], isNull);
    });
  });
}
