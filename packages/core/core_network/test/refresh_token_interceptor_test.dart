import 'dart:async';
import 'dart:io';

import 'package:core_domain/storage/storage_key.dart';
import 'package:core_error/unauthorized_exception.dart';
import 'package:core_global_states/session_repository.dart';
import 'package:core_global_states/token_cache.dart';
import 'package:core_network/interceptor/refresh_token_interceptor.dart';
import 'package:core_network/rest_client.dart';
import 'package:core_network_api/i_token_refresher.dart';
import 'package:core_storage/database/daos/api_cache_dao.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

// ─── Mocks ────────────────────────────────────────────────────────────────────

class MockLocalStorage extends Mock implements LocalStorage {}

class MockRestClient extends Mock implements RestClient {}

class MockTokenRefresher extends Mock implements ITokenRefresher {}

class MockSessionRepository extends Mock implements SessionRepository {}

class MockDio extends Mock implements Dio {}

// ─── Helpers ─────────────────────────────────────────────────────────────────

RequestOptions _opts({String path = '/api/data'}) => RequestOptions(path: path);

DioException _make401(RequestOptions opts) => DioException(
  requestOptions: opts,
  response: Response(
    statusCode: HttpStatus.unauthorized,
    requestOptions: opts,
    data: {'message': 'Unauthorized'},
  ),
  type: DioExceptionType.badResponse,
);

/// What the refresh call itself throws when the server answers [status].
DioException _refreshHttpError(int status) {
  final opts = RequestOptions(path: '/v1/auth/token/refresh');
  return DioException(
    requestOptions: opts,
    response: Response(statusCode: status, requestOptions: opts),
    type: DioExceptionType.badResponse,
  );
}

/// What the refresh call throws when the device has no connection.
DioException _refreshOffline() => DioException(
  requestOptions: RequestOptions(path: '/v1/auth/token/refresh'),
  type: DioExceptionType.connectionError,
  error: const SocketException('Network is unreachable'),
);

const _newTokens = TokenPair(
  accessToken: 'new_access',
  refreshToken: 'new_refresh',
);

class _MockApiCacheDao extends Mock implements ApiCacheDao {}

/// Lets the interceptor's unawaited refresh run to completion.
Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 20));

// ─── Tests ────────────────────────────────────────────────────────────────────

void main() {
  late MockLocalStorage localStorage;
  late MockRestClient restClient;
  late MockTokenRefresher tokenRefresher;
  late MockSessionRepository sessionRepository;
  late TokenCache tokenCache;
  late MockDio mockDio;
  late RefreshTokenInterceptor interceptor;

  setUpAll(() {
    registerFallbackValue(StorageKey.userAccessToken);
    registerFallbackValue(AuthenticationStatus.unauthenticated);
    registerFallbackValue(RequestOptions());
  });

  setUp(() {
    localStorage = MockLocalStorage();
    restClient = MockRestClient();
    tokenRefresher = MockTokenRefresher();
    sessionRepository = MockSessionRepository();
    tokenCache = TokenCache();
    mockDio = MockDio();

    when(() => restClient.getDio()).thenReturn(mockDio);
    when(
      () => localStorage.write<String>(any(), any()),
    ).thenAnswer((_) async {});
    when(
      () => localStorage.write<String?>(any(), any()),
    ).thenAnswer((_) async {});
    when(() => localStorage.clearSession()).thenAnswer((_) async {});
    when(() => sessionRepository.invalidate()).thenReturn(null);
    when(() => sessionRepository.updateStatus(any())).thenReturn(null);

    interceptor = RefreshTokenInterceptor(
      localStorage: localStorage,
      restClient: restClient,
      refresher: tokenRefresher,
      tokenCache: tokenCache,
      sessionRepository: sessionRepository,
      refreshTimeout: const Duration(milliseconds: 50),
    );
  });

  group('RefreshTokenInterceptor —', () {
    test(
      'passes non-401 errors through unchanged without triggering refresh',
      () async {
        final opts = _opts();
        final err = DioException(
          requestOptions: opts,
          response: Response(statusCode: 404, requestOptions: opts),
          type: DioExceptionType.badResponse,
        );
        final handler = _CapturingHandler();

        await interceptor.onError(err, handler);
        verifyNever(() => tokenRefresher.refresh());
      },
    );

    test('successful refresh stores new tokens and updates cache', () async {
      final opts = _opts();
      when(() => tokenRefresher.refresh()).thenAnswer((_) async => _newTokens);
      when<Future<Response<dynamic>>>(
        () => mockDio.fetch<dynamic>(any()),
      ).thenAnswer(
        (_) async => Response<dynamic>(statusCode: 200, requestOptions: opts),
      );

      final handler = _CapturingHandler();
      await interceptor.onError(_make401(opts), handler);
      await _settle();

      expect(tokenCache.accessToken, 'new_access');
      verify(
        () => localStorage.write<String>(
          StorageKey.userAccessToken,
          'new_access',
        ),
      ).called(1);
      verify(
        () => localStorage.write<String>(
          StorageKey.userRefreshToken,
          'new_refresh',
        ),
      ).called(1);
      expect(handler.resolved, hasLength(1));
    });

    test(
      'keeps the stored refresh token when the server does not rotate it',
      () async {
        final opts = _opts();
        when(() => tokenRefresher.refresh()).thenAnswer(
          (_) async => const TokenPair(accessToken: 'new_access'),
        );
        when<Future<Response<dynamic>>>(
          () => mockDio.fetch<dynamic>(any()),
        ).thenAnswer(
          (_) async => Response<dynamic>(statusCode: 200, requestOptions: opts),
        );

        await interceptor.onError(_make401(opts), _CapturingHandler());
        await _settle();

        verifyNever(
          () => localStorage.write<String>(StorageKey.userRefreshToken, any()),
        );
      },
    );

    group('a temporary refresh failure keeps the session —', () {
      Future<_CapturingHandler> runWith(Object refreshError) async {
        tokenCache.set('old_access');
        when(() => tokenRefresher.refresh()).thenThrow(refreshError);
        final handler = _CapturingHandler();
        await expectLater(
          interceptor.onError(_make401(_opts()), handler),
          completes,
        );
        await _settle();
        return handler;
      }

      void expectSessionKept(_CapturingHandler handler) {
        expect(tokenCache.accessToken, 'old_access');
        verifyNever(() => localStorage.clearSession());
        verifyNever(() => sessionRepository.invalidate());
        expect(handler.rejected, hasLength(1));
        // Reported as a connection problem, not as "logged out".
        expect(handler.rejected.single.response?.statusCode, isNull);
        expect(
          handler.rejected.single.error,
          isNot(isA<UnauthorizedException>()),
        );
      }

      test('no connection', () async {
        final handler = await runWith(_refreshOffline());
        expectSessionKept(handler);
        expect(
          handler.rejected.single.type,
          DioExceptionType.connectionError,
        );
      });

      test('server error (503)', () async {
        expectSessionKept(await runWith(_refreshHttpError(503)));
      });

      test('the refresh call times out', () async {
        tokenCache.set('old_access');
        when(() => tokenRefresher.refresh()).thenAnswer(
          (_) => Completer<TokenPair>().future, // never completes
        );
        final handler = _CapturingHandler();
        await interceptor.onError(_make401(_opts()), handler);
        await Future<void>.delayed(const Duration(milliseconds: 120));

        expectSessionKept(handler);
      });

      test('a refresh that answers after the timeout is still used', () async {
        tokenCache.set('old_access');
        final answer = Completer<TokenPair>();
        when(() => tokenRefresher.refresh()).thenAnswer((_) => answer.future);
        when<Future<Response<dynamic>>>(() => mockDio.fetch<dynamic>(any())).thenAnswer(
          (_) async => Response<dynamic>(statusCode: 200, requestOptions: _opts()),
        );
        final first = _CapturingHandler();
        await interceptor.onError(_make401(_opts()), first);
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expectSessionKept(first);

        // A 401 meanwhile joins the running call: the server may already
        // have used up the refresh token.
        final second = _CapturingHandler();
        await interceptor.onError(_make401(_opts()), second);
        answer.complete(_newTokens);
        await _settle();

        verify(() => tokenRefresher.refresh()).called(1);
        expect(tokenCache.accessToken, 'new_access');
        expect(second.resolved, hasLength(1));
      });

      test('a later 401 starts a fresh refresh once back online', () async {
        await runWith(_refreshOffline());

        when(() => tokenRefresher.refresh()).thenAnswer(
          (_) async => _newTokens,
        );
        when<Future<Response<dynamic>>>(
          () => mockDio.fetch<dynamic>(any()),
        ).thenAnswer(
          (_) async =>
              Response<dynamic>(statusCode: 200, requestOptions: _opts()),
        );
        final handler = _CapturingHandler();
        await interceptor.onError(_make401(_opts()), handler);
        await _settle();

        expect(tokenCache.accessToken, 'new_access');
        expect(handler.resolved, hasLength(1));
      });
    });

    group('a rejected refresh ends the session —', () {
      Future<_CapturingHandler> runWith(Object refreshError) async {
        tokenCache.set('old_access');
        when(() => tokenRefresher.refresh()).thenThrow(refreshError);
        final handler = _CapturingHandler();
        await interceptor.onError(_make401(_opts()), handler);
        await _settle();
        return handler;
      }

      void expectSessionEnded(_CapturingHandler handler) {
        expect(tokenCache.accessToken, isNull);
        verify(() => localStorage.clearSession()).called(1);
        verify(() => sessionRepository.invalidate()).called(1);
        expect(handler.rejected, hasLength(1));
        expect(
          handler.rejected.single.response?.statusCode,
          HttpStatus.unauthorized,
        );
      }

      test('the API cache is cleared even when the stored session cannot be', () async {
        when(() => localStorage.clearSession()).thenThrow(Exception('keychain locked'));
        final cache = _MockApiCacheDao();
        when(cache.clearAll).thenAnswer((_) async => 0);
        interceptor = RefreshTokenInterceptor(
          localStorage: localStorage,
          restClient: restClient,
          refresher: tokenRefresher,
          tokenCache: tokenCache,
          sessionRepository: sessionRepository,
          apiCacheDao: cache,
        );

        expectSessionEnded(await runWith(UnauthorizedException()));
        verify(cache.clearAll).called(1);
      });

      for (final status in [400, 401, 403]) {
        test('server answers $status', () async {
          expectSessionEnded(await runWith(_refreshHttpError(status)));
        });
      }

      test('no usable refresh token (UnauthorizedException)', () async {
        expectSessionEnded(await runWith(UnauthorizedException()));
      });
    });

    test('concurrent 401s trigger only one refresh', () async {
      final opts1 = _opts(path: '/api/resource1');
      final opts2 = _opts(path: '/api/resource2');

      var refreshCallCount = 0;
      when(() => tokenRefresher.refresh()).thenAnswer((_) async {
        refreshCallCount++;
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return _newTokens;
      });
      when<Future<Response<dynamic>>>(
        () => mockDio.fetch<dynamic>(any()),
      ).thenAnswer(
        (inv) async => Response<dynamic>(
          statusCode: 200,
          requestOptions: inv.positionalArguments.first as RequestOptions,
        ),
      );

      await Future.wait([
        interceptor.onError(_make401(opts1), _CapturingHandler()),
        interceptor.onError(_make401(opts2), _CapturingHandler()),
      ]);
      await _settle();

      expect(refreshCallCount, 1);
    });

    test('requests queued during a refresh are retried in parallel', () async {
      when(() => tokenRefresher.refresh()).thenAnswer((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        return _newTokens;
      });

      // Every retry waits until all three have started. If the retries ran
      // one after another, the first would never be released.
      var started = 0;
      final allStarted = Completer<void>();
      when<Future<Response<dynamic>>>(
        () => mockDio.fetch<dynamic>(any()),
      ).thenAnswer((inv) async {
        started++;
        if (started == 3) allStarted.complete();
        await allStarted.future.timeout(const Duration(seconds: 2));
        return Response<dynamic>(
          statusCode: 200,
          requestOptions: inv.positionalArguments.first as RequestOptions,
        );
      });

      final handlers = List.generate(3, (_) => _CapturingHandler());
      await Future.wait([
        for (var i = 0; i < 3; i++)
          interceptor.onError(_make401(_opts(path: '/api/r$i')), handlers[i]),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(started, 3);
      for (final h in handlers) {
        expect(h.resolved, hasLength(1));
        expect(h.rejected, isEmpty);
      }
    });
  });

  group('RefreshTokenInterceptor.isSessionRejected —', () {
    test('treats 400/401/403 and UnauthorizedException as a rejection', () {
      expect(
        RefreshTokenInterceptor.isSessionRejected(UnauthorizedException()),
        isTrue,
      );
      for (final s in [400, 401, 403]) {
        expect(
          RefreshTokenInterceptor.isSessionRejected(_refreshHttpError(s)),
          isTrue,
        );
      }
    });

    test('treats connection errors, timeouts and 5xx as temporary', () {
      expect(
        RefreshTokenInterceptor.isSessionRejected(_refreshOffline()),
        isFalse,
      );
      expect(
        RefreshTokenInterceptor.isSessionRejected(TimeoutException('t')),
        isFalse,
      );
      for (final s in [500, 502, 503, 504]) {
        expect(
          RefreshTokenInterceptor.isSessionRejected(_refreshHttpError(s)),
          isFalse,
        );
      }
    });
  });

  group('RefreshTokenInterceptor with a token already refreshed —', () {
    test('a 401 for a request sent with the previous token is retried with '
        'the current one, without another refresh', () async {
      final opts = _opts()..headers['Authorization'] = 'Bearer old_access';
      tokenCache.set('new_access'); // a refresh finished meanwhile
      when<Future<Response<dynamic>>>(
        () => mockDio.fetch<dynamic>(any()),
      ).thenAnswer(
        (_) async => Response<dynamic>(statusCode: 200, requestOptions: opts),
      );

      final handler = _CapturingHandler();
      await interceptor.onError(_make401(opts), handler);
      await _settle();

      verifyNever(() => tokenRefresher.refresh());
      final retried = verify(() => mockDio.fetch<dynamic>(captureAny()))
          .captured
          .single as RequestOptions;
      expect(retried.headers['Authorization'], 'Bearer new_access');
      expect(retried.extra['_token_refreshed'], isTrue);
      expect(handler.resolved, hasLength(1));
    });

    test('a 401 for the current token still refreshes', () async {
      final opts = _opts()..headers['Authorization'] = 'Bearer old_access';
      tokenCache.set('old_access');
      when(() => tokenRefresher.refresh()).thenAnswer((_) async => _newTokens);
      when<Future<Response<dynamic>>>(
        () => mockDio.fetch<dynamic>(any()),
      ).thenAnswer(
        (_) async => Response<dynamic>(statusCode: 200, requestOptions: opts),
      );

      await interceptor.onError(_make401(opts), _CapturingHandler());
      await _settle();

      verify(() => tokenRefresher.refresh()).called(1);
    });
  });

  group('RefreshTokenInterceptor after logout —', () {
    test('a logout while the refresh call is out drops its tokens', () async {
      final opts = _opts();
      tokenCache.set('old_access');
      final refreshCall = Completer<TokenPair>();
      when(() => tokenRefresher.refresh()).thenAnswer((_) => refreshCall.future);

      final handler = _CapturingHandler();
      await interceptor.onError(_make401(opts), handler);

      tokenCache.invalidate(); // the user logs out meanwhile
      refreshCall.complete(_newTokens);
      await _settle();

      expect(tokenCache.accessToken, isNull);
      expect(tokenCache.isSessionEnded, isTrue);
      verifyNever(() => localStorage.write<String>(StorageKey.userAccessToken, any()));
      verifyNever(() => localStorage.write<String>(StorageKey.userRefreshToken, any()));
      verifyNever(() => mockDio.fetch<dynamic>(any()));
      expect(handler.resolved, isEmpty);
      expect(handler.rejected.single.error, isA<UnauthorizedException>());
    });

    test('a logout during the token writes removes what was written', () async {
      final opts = _opts();
      tokenCache.set('old_access');
      when(() => tokenRefresher.refresh()).thenAnswer((_) async => _newTokens);
      when(
        () => localStorage.write<String>(StorageKey.userAccessToken, any()),
      ).thenAnswer((_) async => tokenCache.invalidate());

      final handler = _CapturingHandler();
      await interceptor.onError(_make401(opts), handler);
      await _settle();

      expect(tokenCache.accessToken, isNull);
      verify(() => localStorage.clearSession()).called(1);
      verifyNever(() => sessionRepository.invalidate());
      expect(handler.rejected.single.error, isA<UnauthorizedException>());
    });

    test('a 401 that arrives after logout does not start a refresh', () async {
      tokenCache
        ..set('old_access')
        ..invalidate();

      final handler = _CapturingHandler();
      await interceptor.onError(_make401(_opts()), handler);
      await _settle();

      verifyNever(() => tokenRefresher.refresh());
      expect(handler.rejected.single.error, isA<UnauthorizedException>());
    });
  });
}

// ─── Helpers ─────────────────────────────────────────────────────────────────

/// Minimal handler spy that captures resolve/reject calls without requiring
/// a full Dio interceptor chain.
class _CapturingHandler extends ErrorInterceptorHandler {
  final List<Response<dynamic>> resolved = [];
  final List<DioException> rejected = [];

  @override
  void next(DioException err) {
    // No-op: prevents Dio's internal chain from running in unit tests.
  }

  @override
  void resolve(Response<dynamic> response) => resolved.add(response);

  @override
  void reject(DioException err, [bool callFollowingErrorInterceptor = false]) {
    rejected.add(err);
  }
}
