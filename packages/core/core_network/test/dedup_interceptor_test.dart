import 'package:core_network/interceptor/dedup_interceptor.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockRequestInterceptorHandler extends Mock
    implements RequestInterceptorHandler {}

class MockResponseInterceptorHandler extends Mock
    implements ResponseInterceptorHandler {}

class MockErrorInterceptorHandler extends Mock
    implements ErrorInterceptorHandler {}

void main() {
  setUpAll(() {
    registerFallbackValue(RequestOptions());
    registerFallbackValue(DioException(requestOptions: RequestOptions()));
    registerFallbackValue(Response<void>(requestOptions: RequestOptions()));
  });

  group('DedupInterceptor', () {
    late DedupInterceptor interceptor;

    setUp(() {
      interceptor = DedupInterceptor();
    });

    test('deduplicates identical GET requests', () async {
      final options1 = RequestOptions(path: '/test', method: 'GET');
      final options2 = RequestOptions(path: '/test', method: 'GET');

      final handler1 = MockRequestInterceptorHandler();
      final handler2 = MockRequestInterceptorHandler();

      interceptor.onRequest(options1, handler1);

      // The second request should NOT call handler.next, it should wait for the first to complete
      interceptor.onRequest(options2, handler2);

      verify(() => handler1.next(options1)).called(1);
      verifyNever(() => handler2.next(any()));

      // Now complete the first request
      final response = Response(requestOptions: options1, data: 'success');
      final resHandler = MockResponseInterceptorHandler();
      interceptor.onResponse(response, resHandler);

      verify(() => resHandler.next(response)).called(1);

      // Wait for async operations to complete
      await Future.delayed(Duration.zero);

      // The second request should now resolve with the same response data
      verify(
        () => handler2.resolve(any(that: isA<Response<dynamic>>())),
      ).called(1);
    });

    test('a leader ERROR does not fail followers: they re-issue independently', () async {
      final options1 = RequestOptions(path: '/test', method: 'GET');
      final options2 = RequestOptions(path: '/test', method: 'GET');
      final handler1 = MockRequestInterceptorHandler();
      final handler2 = MockRequestInterceptorHandler();

      interceptor.onRequest(options1, handler1);
      interceptor.onRequest(options2, handler2);
      verifyNever(() => handler2.next(any()));

      // Leader fails (e.g. a 401 the refresh interceptor is about to recover).
      final errHandler = MockErrorInterceptorHandler();
      interceptor.onError(
        DioException(requestOptions: options1, type: DioExceptionType.badResponse),
        errHandler,
      );
      await Future<void>.delayed(Duration.zero);

      // The follower is released to run on its own — NOT rejected.
      verify(() => handler2.next(options2)).called(1);
      verifyNever(() => handler2.reject(any()));
      expect(options2.extra['dedup_follower'], isTrue);
    });

    test('a released follower is not deduplicated again and cannot complete a newer leader', () async {
      final leader = RequestOptions(path: '/test', method: 'GET');
      final follower = RequestOptions(path: '/test', method: 'GET');
      interceptor.onRequest(leader, MockRequestInterceptorHandler());
      final followerHandler = MockRequestInterceptorHandler();
      interceptor.onRequest(follower, followerHandler);
      interceptor.onError(
        DioException(requestOptions: leader),
        MockErrorInterceptorHandler(),
      );
      await Future<void>.delayed(Duration.zero);

      // A NEW leader for the same key starts...
      final newLeader = RequestOptions(path: '/test', method: 'GET');
      final newLeaderHandler = MockRequestInterceptorHandler();
      interceptor.onRequest(newLeader, newLeaderHandler);
      verify(() => newLeaderHandler.next(newLeader)).called(1);

      // ...and the released follower finishing must not complete it.
      interceptor.onResponse(
        Response<dynamic>(requestOptions: follower, data: 'stale'),
        MockResponseInterceptorHandler(),
      );
      final another = RequestOptions(path: '/test', method: 'GET');
      final anotherHandler = MockRequestInterceptorHandler();
      interceptor.onRequest(another, anotherHandler);
      await Future<void>.delayed(Duration.zero);
      verifyNever(() => anotherHandler.resolve(any()));
    });

    test('does not deduplicate requests with a CancelToken', () async {
      final cancelToken = CancelToken();
      final options1 = RequestOptions(
        path: '/test',
        method: 'GET',
        cancelToken: cancelToken,
      );
      final options2 = RequestOptions(
        path: '/test',
        method: 'GET',
        cancelToken: cancelToken,
      );

      final handler1 = MockRequestInterceptorHandler();
      final handler2 = MockRequestInterceptorHandler();

      interceptor.onRequest(options1, handler1);
      interceptor.onRequest(options2, handler2);

      // Both should call handler.next because they have CancelTokens
      verify(() => handler1.next(options1)).called(1);
      verify(() => handler2.next(options2)).called(1);
    });
  });
}
