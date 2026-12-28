import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:core_error/no_connectivity_exception.dart';
import 'package:core_network/interceptor/connectivity_interceptor.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockConnectivity extends Mock implements Connectivity {}

class MockRequestInterceptorHandler extends Mock
    implements RequestInterceptorHandler {}

void main() {
  group('ConnectivityInterceptor', () {
    late MockConnectivity mockConnectivity;
    late MockRequestInterceptorHandler mockHandler;
    late ConnectivityInterceptor interceptor;

    setUp(() {
      mockConnectivity = MockConnectivity();
      mockHandler = MockRequestInterceptorHandler();
      interceptor = ConnectivityInterceptor(connectivity: mockConnectivity);

      registerFallbackValue(
        DioException(requestOptions: RequestOptions()),
      );
      registerFallbackValue(RequestOptions());
    });

    test('should proceed if network is online', () async {
      when(
        () => mockConnectivity.checkConnectivity(),
      ).thenAnswer((_) async => [ConnectivityResult.wifi]);

      final options = RequestOptions(path: '/test');
      await interceptor.onRequest(options, mockHandler);

      verify(() => mockHandler.next(options)).called(1);
      verifyNever(() => mockHandler.reject(any()));
    });

    test('should reject immediately if offline and method is POST', () async {
      when(
        () => mockConnectivity.checkConnectivity(),
      ).thenAnswer((_) async => [ConnectivityResult.none]);

      final options = RequestOptions(path: '/test', method: 'POST');
      await interceptor.onRequest(options, mockHandler);

      final captured = verify(() => mockHandler.reject(captureAny())).captured;
      final dioError = captured.first as DioException;

      expect(dioError.error, isA<NoConnectivityException>());
      expect(dioError.type, DioExceptionType.connectionError);
      verifyNever(() => mockHandler.next(any()));
    });

    test(
      'should wait 500ms and retry if offline and method is GET (Transient Network Handoff)',
      () async {
        // First check: offline
        // Second check: online
        var checkCount = 0;
        when(() => mockConnectivity.checkConnectivity()).thenAnswer((_) async {
          checkCount++;
          if (checkCount == 1) return [ConnectivityResult.none];
          return [ConnectivityResult.wifi];
        });

        final options = RequestOptions(path: '/test', method: 'GET');

        final stopwatch = Stopwatch()..start();
        await interceptor.onRequest(options, mockHandler);
        stopwatch.stop();

        // Ensure it waited around 500ms
        expect(stopwatch.elapsedMilliseconds, greaterThanOrEqualTo(400));

        // Should proceed because it recovered on the second check
        verify(() => mockHandler.next(options)).called(1);
        verifyNever(() => mockHandler.reject(any()));
      },
    );

    test(
      'should reject if offline and method is GET and does NOT recover',
      () async {
        when(
          () => mockConnectivity.checkConnectivity(),
        ).thenAnswer((_) async => [ConnectivityResult.none]);

        final options = RequestOptions(path: '/test', method: 'GET');

        final stopwatch = Stopwatch()..start();
        await interceptor.onRequest(options, mockHandler);
        stopwatch.stop();

        // Ensure it waited around 500ms
        expect(stopwatch.elapsedMilliseconds, greaterThanOrEqualTo(400));

        // Should reject
        final captured = verify(
          () => mockHandler.reject(captureAny()),
        ).captured;
        expect(
          (captured.first as DioException).error,
          isA<NoConnectivityException>(),
        );
        verifyNever(() => mockHandler.next(any()));
      },
    );
  });
}
