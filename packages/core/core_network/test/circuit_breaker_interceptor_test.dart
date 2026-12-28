import 'package:core_error/core_error.dart';
import 'package:core_network/interceptor/circuit_breaker_interceptor.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockRequestInterceptorHandler extends Mock
    implements RequestInterceptorHandler {}

class MockErrorInterceptorHandler extends Mock
    implements ErrorInterceptorHandler {}

class MockResponseInterceptorHandler extends Mock
    implements ResponseInterceptorHandler {}

void main() {
  group('CircuitBreakerInterceptor', () {
    late CircuitBreakerInterceptor interceptor;

    setUp(() {
      interceptor = CircuitBreakerInterceptor(
        failureThreshold: 2,
        resetTimeout: const Duration(milliseconds: 100),
      );
      registerFallbackValue(RequestOptions());
      registerFallbackValue(DioException(requestOptions: RequestOptions()));
    });

    test('opens circuit and blocks requests', () {
      final options = RequestOptions(
        path: 'http://test.com/api',
        method: 'GET',
      );
      final err = DioException(
        requestOptions: options,
        type: DioExceptionType.connectionTimeout,
      );

      // Initialize state
      final initReqHandler = MockRequestInterceptorHandler();
      interceptor.onRequest(options, initReqHandler);

      final errHandler1 = MockErrorInterceptorHandler();
      interceptor.onError(err, errHandler1);

      // A second, separate request fails too (one failure counts per request).
      final errHandler2 = MockErrorInterceptorHandler();
      interceptor.onError(DioException(requestOptions: RequestOptions(path: options.path, method: options.method), type: DioExceptionType.connectionTimeout), errHandler2);

      // Circuit is now OPEN. Next request should fail immediately.
      final reqHandler = MockRequestInterceptorHandler();
      interceptor.onRequest(options, reqHandler);

      verify(
        () => reqHandler.reject(
          any(
            that: isA<DioException>().having(
              (e) => e.error,
              'error',
              isA<CircuitOpenException>(),
            ),
          ),
          // Refused with the following error interceptors still called.
          true,
        ),
      ).called(1);
    });

    test('transitions to halfOpen and blocks burst requests', () async {
      final options = RequestOptions(
        path: 'http://test.com/api',
        method: 'GET',
      );
      final err = DioException(
        requestOptions: options,
        type: DioExceptionType.connectionTimeout,
      );

      // Initialize state
      final initReqHandler = MockRequestInterceptorHandler();
      interceptor.onRequest(options, initReqHandler);

      final errHandler = MockErrorInterceptorHandler();
      interceptor.onError(err, errHandler);
      interceptor.onError(DioException(requestOptions: RequestOptions(path: options.path, method: options.method), type: DioExceptionType.connectionTimeout), errHandler);

      // Wait for reset timeout to expire
      await Future.delayed(const Duration(milliseconds: 150));

      // First request becomes the probe
      final reqHandler1 = MockRequestInterceptorHandler();
      interceptor.onRequest(options, reqHandler1);
      verify(() => reqHandler1.next(options)).called(1);

      // Second request immediately after (burst) should be blocked because probe is in flight
      final reqHandler2 = MockRequestInterceptorHandler();
      interceptor.onRequest(options, reqHandler2);
      verify(
        () => reqHandler2.reject(
          any(
            that: isA<DioException>().having(
              (e) => e.error,
              'error',
              isA<CircuitOpenException>(),
            ),
          ),
          // Refused with the following error interceptors still called.
          true,
        ),
      ).called(1);

      // Completing the probe request successfully should reset the circuit
      final resHandler = MockResponseInterceptorHandler();
      interceptor.onResponse(Response(requestOptions: options), resHandler);

      // Next request should flow freely
      final reqHandler3 = MockRequestInterceptorHandler();
      interceptor.onRequest(options, reqHandler3);
      verify(() => reqHandler3.next(options)).called(1);
    });

    group('probe generation — late responses from an abandoned probe —', () {
      late CircuitBreakerInterceptor genInterceptor;

      setUp(() {
        genInterceptor = CircuitBreakerInterceptor(
          failureThreshold: 2,
          resetTimeout: const Duration(milliseconds: 50),
          probeTimeout: const Duration(milliseconds: 50),
        );
      });

      Future<void> openCircuit(RequestOptions options) async {
        final initReqHandler = MockRequestInterceptorHandler();
        genInterceptor.onRequest(options, initReqHandler);
        final err = DioException(
          requestOptions: options,
          type: DioExceptionType.connectionTimeout,
        );
        final errHandler = MockErrorInterceptorHandler();
        genInterceptor.onError(err, errHandler);
        genInterceptor.onError(DioException(requestOptions: RequestOptions(path: options.path, method: options.method), type: DioExceptionType.connectionTimeout), errHandler);
      }

      test(
        'a late failure from an abandoned probe (A) does NOT reopen the '
        'circuit once the newer probe (B) has already succeeded',
        () async {
          final optionsInit = RequestOptions(path: 'http://test.com/api');
          await openCircuit(optionsInit);

          // resetTimeout elapses -> probe A is armed.
          await Future.delayed(const Duration(milliseconds: 60));
          final optionsA = RequestOptions(path: 'http://test.com/api');
          genInterceptor.onRequest(optionsA, MockRequestInterceptorHandler());

          // probeTimeout elapses without A resolving -> A is "abandoned",
          // probe B is armed to replace it. Circuit is still halfOpen.
          await Future.delayed(const Duration(milliseconds: 60));
          final optionsB = RequestOptions(path: 'http://test.com/api');
          genInterceptor.onRequest(optionsB, MockRequestInterceptorHandler());

          // A now resolves late with a failure, while B is still pending.
          // Without the generation guard this would incorrectly flip the
          // circuit to `open`, based on a probe outcome (A) that isn't the
          // one currently being evaluated (B).
          final errA = DioException(
            requestOptions: optionsA,
            type: DioExceptionType.connectionTimeout,
          );
          genInterceptor.onError(errA, MockErrorInterceptorHandler());

          // B succeeds.
          genInterceptor.onResponse(
            Response(requestOptions: optionsB),
            MockResponseInterceptorHandler(),
          );

          // If A's stale failure had reopened the circuit, this request
          // would be rejected with CircuitOpenException. It must flow freely,
          // proving B's success correctly closed the circuit.
          final optionsD = RequestOptions(path: 'http://test.com/api');
          final reqHandlerD = MockRequestInterceptorHandler();
          genInterceptor.onRequest(optionsD, reqHandlerD);
          verify(() => reqHandlerD.next(optionsD)).called(1);
        },
      );

      test(
        'a late success from an abandoned probe (A) does NOT reset the '
        'circuit while the newer probe (B) is still pending',
        () async {
          final optionsInit = RequestOptions(path: 'http://test.com/api');
          await openCircuit(optionsInit);

          await Future.delayed(const Duration(milliseconds: 60));
          final optionsA = RequestOptions(path: 'http://test.com/api');
          genInterceptor.onRequest(optionsA, MockRequestInterceptorHandler());

          await Future.delayed(const Duration(milliseconds: 60));
          final optionsB = RequestOptions(path: 'http://test.com/api');
          genInterceptor.onRequest(optionsB, MockRequestInterceptorHandler());

          // A resolves late with success while B is still in flight. Without
          // the generation guard this would incorrectly reset() the circuit
          // (closing it, zeroing failureCount) based on A rather than B.
          genInterceptor.onResponse(
            Response(requestOptions: optionsA),
            MockResponseInterceptorHandler(),
          );

          // B is still genuinely in flight, so a burst request must still be
          // rejected. If A's stale success had reset the circuit to closed,
          // this would incorrectly flow through instead.
          final optionsC = RequestOptions(path: 'http://test.com/api');
          final reqHandlerC = MockRequestInterceptorHandler();
          genInterceptor.onRequest(optionsC, reqHandlerC);
          verify(
            () => reqHandlerC.reject(
              any(
                that: isA<DioException>().having(
                  (e) => e.error,
                  'error',
                  isA<CircuitOpenException>(),
                ),
              ),
              // Refused with the following error interceptors still called.
              true,
            ),
          ).called(1);
        },
      );
    });

    group('counting (M1)', () {
      DioException timeout(RequestOptions o) =>
          DioException(requestOptions: o, type: DioExceptionType.receiveTimeout);

      test('one request counts once, however many times its error passes through (retries)', () {
        final breaker = CircuitBreakerInterceptor(failureThreshold: 2);
        final options = RequestOptions(path: 'http://test.com/api', method: 'GET');
        breaker.onRequest(options, MockRequestInterceptorHandler());

        // RetryInterceptor re-sends the same RequestOptions; each attempt's
        // error, and the outer attempts' errors, come back through here.
        for (var i = 0; i < 4; i++) {
          breaker.onError(timeout(options), MockErrorInterceptorHandler());
        }

        final next = MockRequestInterceptorHandler();
        final second = RequestOptions(path: 'http://test.com/api', method: 'GET');
        breaker.onRequest(second, next);
        verify(() => next.next(second)).called(1);
      });

      test('connection errors (device offline) never open the circuit', () {
        final breaker = CircuitBreakerInterceptor(failureThreshold: 2);
        for (var i = 0; i < 5; i++) {
          final o = RequestOptions(path: 'http://test.com/api', method: 'GET');
          breaker.onRequest(o, MockRequestInterceptorHandler());
          breaker.onError(
            DioException(requestOptions: o, type: DioExceptionType.connectionError),
            MockErrorInterceptorHandler(),
          );
        }

        final next = MockRequestInterceptorHandler();
        final o = RequestOptions(path: 'http://test.com/api', method: 'GET');
        breaker.onRequest(o, next);
        verify(() => next.next(o)).called(1);
      });
    });
  });
}
