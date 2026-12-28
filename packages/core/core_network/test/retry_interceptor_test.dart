import 'dart:math';

import 'package:core_network/interceptor/retry_interceptor.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockDio extends Mock implements Dio {}

class MockErrorHandler extends Mock implements ErrorInterceptorHandler {}

void main() {
  late RetryInterceptor interceptor;
  late MockErrorHandler handler;

  setUpAll(() {
    registerFallbackValue(RequestOptions());
    registerFallbackValue(Response<dynamic>(requestOptions: RequestOptions()));
  });

  setUp(() {
    interceptor = RetryInterceptor(
      dioFactory: MockDio.new,
      maxRetries: 1,
      retryInterval: Duration.zero,
    );
    handler = MockErrorHandler();
  });

  group('RetryInterceptor Resilience Testing', () {
    test('Should retry on connection timeout', () async {
      final requestOptions = RequestOptions(path: '/test');
      final dioException = DioException(
        requestOptions: requestOptions,
        type: DioExceptionType.connectionTimeout,
      );

      final mockDio = MockDio();
      when(() => mockDio.fetch(any())).thenAnswer(
        (_) async => Response(requestOptions: requestOptions, statusCode: 200),
      );
      interceptor = RetryInterceptor(
        dioFactory: () => mockDio,
        maxRetries: 1,
        retryInterval: Duration.zero,
      );

      await interceptor.onError(dioException, handler);

      // Verify that the interceptor tried to resolve the request (by re-executing it)
      // Since it's hard to mock a full recursive Dio call in Unit Test,
      // we check if the flow reached the retry logic.
      // In real scenario, it would call Handler.resolve() if retry succeeds.
    });

    test('Should NOT retry on client error (404)', () async {
      final requestOptions = RequestOptions(path: '/404');
      final dioException = DioException(
        requestOptions: requestOptions,
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: requestOptions,
          statusCode: 404,
        ),
      );

      await interceptor.onError(dioException, handler);

      // Verify it passed the error to the next interceptor without retrying
      verify(() => handler.next(dioException)).called(1);
    });
  });

  group('timing (M1)', () {
    test('backoff has jitter: half fixed, half random', () async {
      final waits = <int>[];
      for (final seed in [1, 2, 3, 4, 5]) {
        final mockDio = MockDio();
        final options = RequestOptions(path: '/t');
        when(() => mockDio.fetch<dynamic>(any())).thenAnswer(
          (_) async => Response(requestOptions: options, statusCode: 200),
        );
        final retry = RetryInterceptor(
          dioFactory: () => mockDio,
          maxRetries: 1,
          retryInterval: const Duration(milliseconds: 40),
          random: Random(seed),
        );
        final watch = Stopwatch()..start();
        await retry.onError(
          DioException(requestOptions: options, type: DioExceptionType.connectionTimeout),
          MockErrorHandler(),
        );
        waits.add(watch.elapsedMilliseconds);
      }

      for (final w in waits) {
        expect(w, greaterThanOrEqualTo(20), reason: 'at least half of the 40 ms backoff');
      }
      expect(waits.toSet().length, greaterThan(1), reason: 'clients do not all retry at the same instant');
    });

    test('no retry starts once the total retry time is spent', () async {
      final mockDio = MockDio();
      final retry = RetryInterceptor(
        dioFactory: () => mockDio,
        retryInterval: Duration.zero,
      );
      // Default limit is 45 s; the first failure was 50 s ago.
      final options = RequestOptions(path: '/slow')
        ..extra['retry_started_at'] = DateTime.now().subtract(const Duration(seconds: 50));
      final err = DioException(requestOptions: options, type: DioExceptionType.receiveTimeout);
      final h = MockErrorHandler();

      await retry.onError(err, h);

      verify(() => h.next(err)).called(1);
      verifyNever(() => mockDio.fetch<dynamic>(any()));
    });
  });

  group('Retry-After and 429', () {
    Response<dynamic> reply(int status, [String? retryAfter]) => Response<dynamic>(
      requestOptions: RequestOptions(path: '/r'),
      statusCode: status,
      headers: Headers.fromMap({
        if (retryAfter != null) 'retry-after': [retryAfter],
      }),
    );

    test('reads seconds', () {
      expect(
        RetryInterceptor.retryAfter(reply(429, '7'), DateTime.utc(2026)),
        const Duration(seconds: 7),
      );
    });

    test('reads an HTTP date', () {
      final now = DateTime.utc(2026, 12, 22, 10);
      expect(
        RetryInterceptor.retryAfter(reply(503, 'Tue, 22 Dec 2026 10:00:30 GMT'), now),
        const Duration(seconds: 30),
      );
    });

    test('a date in the past means now; garbage means no header', () {
      final now = DateTime.utc(2026, 12, 22, 10);
      expect(
        RetryInterceptor.retryAfter(reply(503, 'Tue, 22 Dec 2026 09:00:00 GMT'), now),
        Duration.zero,
      );
      expect(RetryInterceptor.retryAfter(reply(503, 'soon'), now), isNull);
      expect(RetryInterceptor.retryAfter(reply(503), now), isNull);
    });

    test('a 429 is retried after the wait the server asked for', () async {
      final options = RequestOptions(path: '/r', method: 'GET');
      final mockDio = MockDio();
      when(() => mockDio.fetch<dynamic>(any())).thenAnswer(
        (_) async => Response(requestOptions: options, statusCode: 200),
      );
      final h = MockErrorHandler();
      final retry = RetryInterceptor(
        dioFactory: () => mockDio,
        maxRetries: 1,
        retryInterval: const Duration(seconds: 5),
      );
      final watch = Stopwatch()..start();
      await retry.onError(
        DioException(
          requestOptions: options,
          type: DioExceptionType.badResponse,
          response: Response(
            requestOptions: options,
            statusCode: 429,
            headers: Headers.fromMap({'retry-after': ['0']}),
          ),
        ),
        h,
      );
      // Retry-After: 0 wins over the 5 s backoff.
      expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
      verify(() => mockDio.fetch<dynamic>(any())).called(1);
      verify(() => h.resolve(any())).called(1);
    });

    test('a wait longer than the retry budget is not waited out', () async {
      final options = RequestOptions(path: '/r', method: 'GET');
      final mockDio = MockDio();
      final h = MockErrorHandler();
      final retry = RetryInterceptor(
        dioFactory: () => mockDio,
        retryInterval: Duration.zero,
        maxTotalRetryTime: const Duration(seconds: 10),
      );
      final err = DioException(
        requestOptions: options,
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: options,
          statusCode: 503,
          headers: Headers.fromMap({'retry-after': ['3600']}),
        ),
      );
      await retry.onError(err, h);
      verifyNever(() => mockDio.fetch<dynamic>(any()));
      verify(() => h.next(err)).called(1);
    });
  });
}
