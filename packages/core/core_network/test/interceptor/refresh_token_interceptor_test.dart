import 'dart:async';

import 'package:core_domain/storage/storage_key.dart';
import 'package:core_global_states/session_repository.dart';
import 'package:core_global_states/token_cache.dart';
import 'package:core_network/interceptor/refresh_token_interceptor.dart';
import 'package:core_network/rest_client.dart';
import 'package:core_network_api/i_token_refresher.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockLocalStorage extends Mock implements LocalStorage {}

class MockRestClient extends Mock implements RestClient {}

class MockITokenRefresher extends Mock implements ITokenRefresher {}

class MockTokenCache extends Mock implements TokenCache {}

class MockSessionRepository extends Mock implements SessionRepository {}

class MockDio extends Mock implements Dio {}

class MockErrorInterceptorHandler extends Mock
    implements ErrorInterceptorHandler {}

void main() {
  late RefreshTokenInterceptor interceptor;
  late MockLocalStorage mockLocalStorage;
  late MockRestClient mockRestClient;
  late MockITokenRefresher mockRefresher;
  late MockTokenCache mockTokenCache;
  late MockSessionRepository mockSessionRepository;

  setUpAll(() {
    registerFallbackValue(StorageKey.userAccessToken);
    registerFallbackValue(RequestOptions());
  });

  setUp(() {
    mockLocalStorage = MockLocalStorage();
    mockRestClient = MockRestClient();
    mockRefresher = MockITokenRefresher();
    mockTokenCache = MockTokenCache();
    mockSessionRepository = MockSessionRepository();
    when(() => mockTokenCache.isSessionEnded).thenReturn(false);
    when(() => mockTokenCache.sessionEpoch).thenReturn(0);

    interceptor = RefreshTokenInterceptor(
      localStorage: mockLocalStorage,
      restClient: mockRestClient,
      refresher: mockRefresher,
      tokenCache: mockTokenCache,
      sessionRepository: mockSessionRepository,
    );
  });

  test('should queue concurrent requests and only refresh once', () async {
    // Setup
    final dioError = DioException(
      requestOptions: RequestOptions(path: '/api/test'),
      response: Response(
        statusCode: 401,
        requestOptions: RequestOptions(path: '/api/test'),
      ),
    );
    final handler = MockErrorInterceptorHandler();

    when(() => mockRefresher.refresh()).thenAnswer(
      (_) async => const TokenPair(
        accessToken: 'new_token',
        refreshToken: 'new_refresh',
      ),
    );
    when(
      () => mockLocalStorage.write<String>(any(), any()),
    ).thenAnswer((_) => Future<void>.value());
    when(() => mockTokenCache.set(any())).thenReturn(null);
    final mockDio = MockDio();
    when(() => mockDio.fetch(any())).thenAnswer(
      (_) async => Response(
        requestOptions: RequestOptions(path: '/api/test'),
        statusCode: 200,
      ),
    );
    when(() => mockRestClient.getDio()).thenReturn(mockDio);

    // Trigger
    unawaited(interceptor.onError(dioError, handler));
    unawaited(interceptor.onError(dioError, handler));

    // The stored session is read before the refresh call goes out.
    await Future<void>.delayed(const Duration(milliseconds: 20));

    // Assert: Only 1 refresh call should have been made
    verify(() => mockRefresher.refresh()).called(1);
  });
}
