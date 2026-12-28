import 'dart:convert';

import 'package:core_domain/domain/session_signing_key.dart';
import 'package:feature_auth_api/feature_auth_api.dart' show User;
import 'package:core_global_states/session_repository.dart';
import 'package:core_global_states/token_cache.dart';
import 'package:feature_auth/data/models/login_request.dart';
import 'package:feature_auth/data/models/login_response.dart';
import 'package:feature_auth/data/remote/user_remote_data_source.dart';
import 'package:feature_auth/data/repository/user_repository.dart';
import 'package:flutter_base_core/services/i_biometric_service.dart';
import 'package:flutter_base_core/storage/database/app_database.dart' hide User;
import 'package:flutter_base_core/storage/database/daos/outbox_dao.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:core_domain/storage/storage_key.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockLocalStorage extends Mock implements LocalStorage {}
class MockUserRemoteDataSource extends Mock implements UserRemoteDataSource {}
class MockLocalDatabase extends Mock implements LocalDatabase {}
class MockBiometricService extends Mock implements IBiometricService {}
class MockOutboxDao extends Mock implements OutboxDao {}

void main() {
  late MockLocalStorage mockStorage;
  late MockUserRemoteDataSource mockRemoteDataSource;
  late MockLocalDatabase mockDb;
  late MockOutboxDao mockOutboxDao;
  late UserRepositoryImpl userRepository;
  late TokenCache tokenCache;

  setUpAll(() {
    registerFallbackValue(const OutboxItemsCompanion());
    registerFallbackValue(StorageKey.userInfo);
    registerFallbackValue(LoginRequest(email: '', password: ''));
  });

  setUp(() {
    mockStorage = MockLocalStorage();
    mockRemoteDataSource = MockUserRemoteDataSource();
    mockDb = MockLocalDatabase();
    mockOutboxDao = MockOutboxDao();
    tokenCache = TokenCache();

    userRepository = UserRepositoryImpl(
      mockStorage,
      mockRemoteDataSource,
      mockDb,
      mockOutboxDao,
      tokenCache,
    );

    // Mock transaction to immediately execute the callback
    when(() => mockDb.transaction<void>(any())).thenAnswer((invocation) async {
      final callback = invocation.positionalArguments[0] as Future<void> Function();
      await callback();
    });
    when(() => mockDb.transaction<dynamic>(any())).thenAnswer((invocation) async {
      final callback = invocation.positionalArguments[0] as Future<void> Function();
      await callback();
    });
    when(() => mockDb.transaction<Null>(any())).thenAnswer((invocation) async {
      final callback = invocation.positionalArguments[0] as Future<void> Function();
      await callback();
    });
  });

  group('UserRepositoryImpl - updateProfileOffline', () {
    test('Should execute cache write and outbox insertion in transaction', () async {
      // Arrange
      const userId = 42;
      final fields = {'name': 'Updated Name'};
      
      when(() => mockOutboxDao.insertItem(any())).thenAnswer((_) async => 1);
      when(() => mockStorage.write(any(), any())).thenAnswer((_) async => {});
      // Signed in as user 42.
      tokenCache.set('token-of-42');
      when(() => mockStorage.read<String>(StorageKey.outboxAccount))
          .thenAnswer((_) async => 'user:42');

      // Act
      await userRepository.updateProfileOffline(userId, fields: fields);

      // Assert
      verify(() => mockDb.transaction<Null>(any())).called(1);
      final item = verify(() => mockOutboxDao.insertItem(captureAny()))
          .captured
          .single as OutboxItemsCompanion;
      // Sent only while this account is signed in.
      expect(item.accountId.value, 'user:42');
    });

    test('queues nothing while no one is signed in', () async {
      tokenCache.invalidate();

      final result =
          await userRepository.updateProfileOffline(42, fields: {'name': 'x'});

      expect(result.isSuccess, isFalse);
      verifyNever(() => mockOutboxDao.insertItem(any()));
    });
  });

  group('UserRepositoryImpl - deleteAccount', () {
    test('deletes on the server, then wipes the session, personal keys and database', () async {
      tokenCache.set('token-of-alice');
      when(() => mockRemoteDataSource.deleteAccount()).thenAnswer((_) async {});
      when(() => mockStorage.clearSession()).thenAnswer((_) async {});
      when(() => mockStorage.delete(any())).thenAnswer((_) async {});
      when(() => mockDb.clearAllTables()).thenAnswer((_) async {});

      final biometrics = MockBiometricService();
      when(biometrics.clearToken).thenAnswer((_) async {});
      userRepository = UserRepositoryImpl(
        mockStorage,
        mockRemoteDataSource,
        mockDb,
        mockOutboxDao,
        tokenCache,
        biometrics: biometrics,
      );

      final result = await userRepository.deleteAccount();

      expect(result.isSuccess, isTrue);
      expect(tokenCache.accessToken, isNull);
      verifyInOrder([
        () => mockRemoteDataSource.deleteAccount(),
        () => mockStorage.clearSession(),
      ]);
      verify(biometrics.clearToken).called(1);
      verify(() => mockStorage.delete(StorageKey.secureMemo)).called(1);
      verify(() => mockDb.clearAllTables()).called(1);
      verifyNever(() => mockStorage.delete(StorageKey.telemetryConsent));
    });

    test('touches nothing local when the server refuses', () async {
      tokenCache.set('token-of-alice');
      when(() => mockRemoteDataSource.deleteAccount()).thenThrow(Exception('offline'));

      final result = await userRepository.deleteAccount();

      expect(result.isFailure, isTrue);
      expect(tokenCache.accessToken, 'token-of-alice');
      verifyNever(() => mockStorage.clearSession());
      verifyNever(() => mockDb.clearAllTables());
    });
  });

  group('UserRepositoryImpl - the session ends app-wide', () {
    UserRepositoryImpl withSession(SessionRepository sessions) => UserRepositoryImpl(
          mockStorage,
          mockRemoteDataSource,
          mockDb,
          mockOutboxDao,
          tokenCache,
          sessionRepository: sessions,
        );

    test("logout runs every feature's session-end cleanup and reports signed out", () async {
      final sessions = SessionRepository(tokenCache);
      addTearDown(sessions.close);
      var cleaned = 0;
      sessions.onSessionEnd(() async => cleaned++);
      final statuses = <AuthenticationStatus>[];
      sessions.status.listen(statuses.add);
      tokenCache.set('token-of-alice');
      when(() => mockStorage.clearSession()).thenAnswer((_) async {});
      when(() => mockDb.clearSessionData()).thenAnswer((_) async {});

      expect((await withSession(sessions).logout()).isSuccess, isTrue);
      await sessions.sessionEndSettled;
      await pumpEventQueue();

      expect(cleaned, 1);
      expect(statuses, [AuthenticationStatus.unauthenticated]);
    });

    test('a logout whose local clearing fails still ends the session and tells the server', () async {
      final sessions = SessionRepository(tokenCache);
      addTearDown(sessions.close);
      var cleaned = 0;
      sessions.onSessionEnd(() async => cleaned++);
      final statuses = <AuthenticationStatus>[];
      sessions.status.listen(statuses.add);
      tokenCache.set('token-of-alice');
      when(() => mockStorage.read<String>(StorageKey.userRefreshToken))
          .thenAnswer((_) async => 'refresh-of-alice');
      when(() => mockRemoteDataSource.logout(any())).thenAnswer((_) async {});
      when(() => mockStorage.clearSession()).thenThrow(Exception('keychain locked'));

      final result = await withSession(sessions).logout();
      await sessions.sessionEndSettled;
      await pumpEventQueue();

      expect(result.isSuccess, isFalse, reason: 'the failure is still reported');
      expect(statuses, [AuthenticationStatus.unauthenticated]);
      expect(cleaned, 1);
      verify(() => mockRemoteDataSource.logout('refresh-of-alice')).called(1);
    });

    test('a failed account deletion on the server keeps the session', () async {
      final sessions = SessionRepository(tokenCache);
      addTearDown(sessions.close);
      final statuses = <AuthenticationStatus>[];
      sessions.status.listen(statuses.add);
      tokenCache.set('token-of-alice');
      when(() => mockRemoteDataSource.deleteAccount()).thenThrow(Exception('offline'));

      expect((await withSession(sessions).deleteAccount()).isSuccess, isFalse);
      await pumpEventQueue();

      expect(statuses, isEmpty);
      expect(tokenCache.accessToken, 'token-of-alice');
    });

    test('deleting the account runs them as well', () async {
      final sessions = SessionRepository(tokenCache);
      addTearDown(sessions.close);
      var cleaned = 0;
      sessions.onSessionEnd(() async => cleaned++);
      tokenCache.set('token-of-alice');
      when(() => mockRemoteDataSource.deleteAccount()).thenAnswer((_) async {});
      when(() => mockStorage.clearSession()).thenAnswer((_) async {});
      when(() => mockStorage.delete(any())).thenAnswer((_) async {});
      when(() => mockDb.clearAllTables()).thenAnswer((_) async {});

      expect((await withSession(sessions).deleteAccount()).isSuccess, isTrue);
      await sessions.sessionEndSettled;

      expect(cleaned, 1);
    });
  });

  group('UserRepositoryImpl - in-memory token across accounts', () {
    test('logout clears the cached token so it is not sent again', () async {
      tokenCache.set('token-of-alice');
      when(() => mockStorage.clearSession()).thenAnswer((_) async {});
      when(() => mockDb.clearSessionData()).thenAnswer((_) async {});

      await userRepository.logout();

      expect(tokenCache.accessToken, isNull);
    });

    test(
        'logout keeps the writes still waiting in the outbox for that account, '
        'and clears the rest of the database', () async {
      tokenCache.set('token-of-alice');
      when(() => mockStorage.read<String>(StorageKey.outboxAccount))
          .thenAnswer((_) async => 'user:1');
      when(() => mockOutboxDao.assignUnowned(any())).thenAnswer((_) async => 2);
      when(() => mockStorage.clearSession()).thenAnswer((_) async {});
      when(() => mockDb.clearSessionData()).thenAnswer((_) async {});

      final result = await userRepository.logout();

      expect(result.isSuccess, isTrue);
      // Rows queued before accounts were recorded belong to this session.
      verify(() => mockOutboxDao.assignUnowned('user:1')).called(1);
      verify(() => mockDb.clearSessionData()).called(1);
      verifyNever(() => mockDb.clearAllTables());
    });

    test('logout ends the session on the server with the stored refresh token', () async {
      tokenCache.set('token-of-alice');
      when(() => mockStorage.read<String>(StorageKey.userRefreshToken))
          .thenAnswer((_) async => 'refresh-of-alice');
      when(() => mockRemoteDataSource.logout(any())).thenAnswer((_) async {});
      when(() => mockStorage.clearSession()).thenAnswer((_) async {});
      when(() => mockDb.clearSessionData()).thenAnswer((_) async {});

      final result = await userRepository.logout();
      await pumpEventQueue();

      expect(result.isSuccess, isTrue);
      verify(() => mockRemoteDataSource.logout('refresh-of-alice')).called(1);
    });

    test('logout succeeds on the device when the server cannot be reached', () async {
      tokenCache.set('token-of-alice');
      when(() => mockStorage.read<String>(StorageKey.userRefreshToken))
          .thenAnswer((_) async => 'refresh-of-alice');
      when(() => mockRemoteDataSource.logout(any()))
          .thenThrow(Exception('offline'));
      when(() => mockStorage.clearSession()).thenAnswer((_) async {});
      when(() => mockDb.clearSessionData()).thenAnswer((_) async {});

      final result = await userRepository.logout();
      await pumpEventQueue();

      expect(result.isSuccess, isTrue);
      expect(tokenCache.accessToken, isNull);
      verify(() => mockStorage.clearSession()).called(1);
    });

    test('logout clears the cached token even if clearing storage fails',
        () async {
      tokenCache.set('token-of-alice');
      when(() => mockStorage.clearSession()).thenThrow(Exception('keychain'));

      final result = await userRepository.logout();

      expect(result.isFailure, isTrue);
      expect(tokenCache.accessToken, isNull);
    });

    test(
        'login caches the new token before the profile call, replacing a '
        'token left from a previous account', () async {
      tokenCache.set('token-of-alice');
      String? tokenDuringProfileCall;
      when(() => mockStorage.delete(any())).thenAnswer((_) async {});
      when(() => mockStorage.write(any(), any())).thenAnswer((_) async {});
      when(() => mockStorage.write<String>(any(), any()))
          .thenAnswer((_) async {});
      when(() => mockRemoteDataSource.login(any())).thenAnswer(
        (_) async => LoginResponse(
          id: 2,
          accessToken: 'token-of-bob',
          refreshToken: 'refresh-of-bob',
        ),
      );
      when(() => mockRemoteDataSource.getProfile(2)).thenAnswer((_) async {
        tokenDuringProfileCall = tokenCache.accessToken;
        return User(id: 2, name: 'Bob', email: 'bob@example.com');
      });

      final result = await userRepository.loginAndGetProfile(
        email: 'bob@example.com',
        password: 'password123',
      );

      expect(result.isSuccess, isTrue);
      expect(tokenDuringProfileCall, 'token-of-bob');
      expect(tokenCache.accessToken, 'token-of-bob');
    });
  });

  test('a login whose profile cannot be loaded leaves no half-made session behind', () async {
    when(() => mockStorage.delete(any())).thenAnswer((_) async {});
    when(() => mockStorage.write(any(), any())).thenAnswer((_) async {});
    when(() => mockStorage.write<String>(any(), any())).thenAnswer((_) async {});
    when(() => mockStorage.clearSession()).thenAnswer((_) async {});
    when(() => mockRemoteDataSource.login(any())).thenAnswer(
      (_) async => LoginResponse(id: 2, accessToken: 'token-of-bob', refreshToken: 'refresh-of-bob'),
    );
    when(() => mockRemoteDataSource.getProfile(2)).thenThrow(Exception('profile: 500'));
    when(() => mockRemoteDataSource.logout(any())).thenAnswer((_) async {});

    final result = await userRepository.loginAndGetProfile(
      email: 'bob@example.com',
      password: 'password123',
    );

    expect(result.isFailure, isTrue);
    // Nothing of the new session stays: no cached token for requests or the
    // outbox worker, and the stored tokens are gone.
    expect(tokenCache.accessToken, isNull);
    expect(tokenCache.isSessionEnded, isTrue);
    verify(() => mockStorage.clearSession()).called(1);
    await pumpEventQueue();
    // ...and the session the server opened is ended there too.
    verify(() => mockRemoteDataSource.logout('refresh-of-bob')).called(1);
  });

  group('UserRepositoryImpl - session signing key', () {
    final keyBytes = List<int>.generate(32, (i) => i);

    void stubLogin({String? signingKeyId, String? signingKey}) {
      when(() => mockStorage.delete(any())).thenAnswer((_) async {});
      when(() => mockStorage.write<String>(any(), any()))
          .thenAnswer((_) async {});
      when(() => mockStorage.write(any(), any())).thenAnswer((_) async {});
      when(() => mockRemoteDataSource.login(any())).thenAnswer(
        (_) async => LoginResponse(
          id: 2,
          accessToken: 'a',
          refreshToken: 'r',
          signingKeyId: signingKeyId,
          signingKey: signingKey,
          signingKeyExpiresAt: 1900000000,
        ),
      );
      when(() => mockRemoteDataSource.getProfile(2)).thenAnswer(
        (_) async => User(id: 2, name: 'Bob', email: 'bob@example.com'),
      );
    }

    test('login stores and caches the key the backend issued', () async {
      stubLogin(signingKeyId: 'sk_9', signingKey: base64Url.encode(keyBytes));

      await userRepository.loginAndGetProfile(
        email: 'bob@example.com',
        password: 'password123',
      );

      final stored = verify(
        () => mockStorage.write<String>(
          StorageKey.sessionSigningKey,
          captureAny(),
        ),
      ).captured.single as String;
      final key = SessionSigningKey.decode(stored)!;
      expect(key.id, 'sk_9');
      expect(key.secret, keyBytes);
      final cached = await tokenCache.loadSigningKeyOnce(
        () async => fail('must be cached'),
      );
      expect(cached?.id, 'sk_9');
    });

    test("without a key, login removes a previous session's key", () async {
      tokenCache.setSigningKey(
        SessionSigningKey(id: 'old', secret: keyBytes),
      );
      stubLogin();

      await userRepository.loginAndGetProfile(
        email: 'bob@example.com',
        password: 'password123',
      );

      verify(() => mockStorage.delete(StorageKey.sessionSigningKey)).called(1);
      expect(await tokenCache.loadSigningKeyOnce(() async => null), isNull);
    });
  });
}
