import 'dart:typed_data';

import 'package:core_error/core_error.dart';
import 'package:core_network/interceptor/circuit_breaker_interceptor.dart';
import 'package:core_network/interceptor/dedup_interceptor.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers every request with [status], counting what reaches the network.
class _CountingAdapter implements HttpClientAdapter {
  _CountingAdapter(this.status);

  int status;
  int calls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls++;
    return ResponseBody.fromString(
      '{"ok":true}',
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// Ends the request in onRequest the way Dio does by default: the
/// following interceptors' onError (DedupInterceptor's included) never run.
class _EndsRequestQuietly extends Interceptor {
  bool active = true;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (!active) return handler.next(options);
    handler.reject(DioException(requestOptions: options, error: 'stopped'));
  }
}

/// Answers in onRequest without calling the following response
/// interceptors, as Dio's resolve() does by default.
class _AnswersQuietly extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    handler.resolve(Response<dynamic>(requestOptions: options, data: 'mock', statusCode: 200));
  }
}

Dio _dio(HttpClientAdapter adapter, List<Interceptor> interceptors) {
  final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
    ..httpClientAdapter = adapter;
  dio.interceptors.addAll(interceptors);
  return dio;
}

void main() {
  // Short enough that a request left waiting fails the test quickly.
  const quick = Duration(seconds: 2);

  group('DedupInterceptor when the leader ends before the network', () {
    test('an open circuit does not leave the next identical GET waiting', () async {
      final adapter = _CountingAdapter(500);
      final dio = _dio(adapter, [
        DedupInterceptor(),
        CircuitBreakerInterceptor(failureThreshold: 1, resetTimeout: const Duration(minutes: 1)),
      ]);

      // One 5xx opens the circuit.
      await expectLater(dio.get<dynamic>('/items'), throwsA(isA<DioException>()));

      // Refused by the open circuit, then the same GET again: both must fail
      // at once with CircuitOpenException, not wait for a leader that ended.
      for (var i = 0; i < 2; i++) {
        await expectLater(
          dio.get<dynamic>('/items').timeout(quick),
          throwsA(isA<DioException>().having((e) => e.error, 'error', isA<CircuitOpenException>())),
        );
      }
      expect(adapter.calls, 1);
    });

    test('the circuit does not count its own refusals', () async {
      final adapter = _CountingAdapter(500);
      final breaker = CircuitBreakerInterceptor(
        failureThreshold: 1,
        resetTimeout: const Duration(milliseconds: 500),
      );
      final dio = _dio(adapter, [DedupInterceptor(), breaker]);

      await expectLater(dio.get<dynamic>('/items'), throwsA(isA<DioException>()));
      await expectLater(
        dio.get<dynamic>('/items'),
        throwsA(isA<DioException>().having((e) => e.error, 'error', isA<CircuitOpenException>())),
      );

      // After the reset timeout the next request is the probe and reaches
      // the server; a refusal counted as a failure would have kept it open.
      await Future<void>.delayed(const Duration(milliseconds: 600));
      adapter.status = 200;
      final response = await dio.get<dynamic>('/items').timeout(quick);
      expect(response.statusCode, 200);
      expect(adapter.calls, 2);
    });

    test('a request ended quietly by a later interceptor does not block the next one', () async {
      final adapter = _CountingAdapter(200);
      final stopper = _EndsRequestQuietly();
      final dio = _dio(adapter, [
        DedupInterceptor(followerTimeout: const Duration(milliseconds: 200)),
        stopper,
      ]);

      await expectLater(dio.get<dynamic>('/items'), throwsA(isA<DioException>()));

      // The leader above never told DedupInterceptor it finished. The next
      // identical GET goes out on its own after the follower timeout instead
      // of failing.
      stopper.active = false;
      final response = await dio.get<dynamic>('/items').timeout(quick);
      expect(response.statusCode, 200);
      expect(adapter.calls, 1);
    });

    test('a request answered by a later interceptor does not block the next one', () async {
      final dio = _dio(_CountingAdapter(200), [
        DedupInterceptor(followerTimeout: const Duration(milliseconds: 200)),
        _AnswersQuietly(),
      ]);

      expect((await dio.get<dynamic>('/items')).data, 'mock');
      expect((await dio.get<dynamic>('/items').timeout(quick)).data, 'mock');
    });
  });
}
