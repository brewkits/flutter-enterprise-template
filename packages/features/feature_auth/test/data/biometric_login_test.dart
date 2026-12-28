import 'dart:io';

import 'package:core_domain/core_domain.dart';
import 'package:core_global_states/authentication_cubit.dart';
import 'package:core_global_states/session_repository.dart';
import 'package:core_global_states/token_cache.dart';
import 'package:core_network_api/i_rest_client.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:feature_auth/data/biometric_login.dart';
import 'package:feature_auth/data/remote/user_remote_data_source.dart';
import 'package:feature_auth/data/repository/user_repository.dart';
import 'package:flutter_base_core/error/biometric_exception.dart';
import 'package:flutter_base_core/services/biometric_service_impl.dart';
import 'package:flutter_base_core/services/biometric_vault.dart';
import 'package:flutter_base_core/storage/database/app_database.dart' hide User;
import 'package:flutter_base_core/storage/database/daos/outbox_dao.dart';
import 'package:flutter_base_mock_server/mock_server.dart';
import 'package:flutter_base_testing/flutter_base_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

/// The operating system's part: a secret behind a prompt.
class _Vault implements BiometricVault {
  String? secret;
  Exception? refusal;

  @override
  bool get writePrompts => true;

  @override
  Future<String?> read({required String title, required String cancelLabel}) async {
    if (refusal case final e?) throw e;
    return secret;
  }

  @override
  Future<void> write(String secret, {required String title, required String cancelLabel}) async {
    if (refusal case final e?) throw e;
    this.secret = secret;
  }

  @override
  Future<void> delete() async => secret = null;
}

class _Toggles extends Mock implements IFeatureToggleService {}

class _Client implements IRestClient {
  _Client(this.baseUrl, this.tokens);

  final String baseUrl;
  final TokenCache tokens;

  @override
  Dio getDio({String? customUrl, bool isUpload = false}) => Dio(BaseOptions(baseUrl: baseUrl))
    ..interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final token = tokens.accessToken;
          if (token != null) options.headers['Authorization'] = 'Bearer $token';
          handler.next(options);
        },
      ),
    );

  @override
  Dio getDioForDownload() => getDio();
}

/// Biometric login against the stateful mock backend: everything real except
/// the operating system's vault.
void main() {
  late MockServer server;
  late InMemoryLocalStorage storage;
  late TokenCache tokens;
  late LocalDatabase db;
  late SessionRepository sessions;
  late AuthenticationCubit auth;
  late _Vault vault;
  late UserRepositoryImpl repository;
  late BiometricLogin login;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = null;
    server = await MockServer.start(
      config: const ServerConfig(requireHmac: false, requireApiKey: false),
    );
    storage = InMemoryLocalStorage();
    tokens = TokenCache();
    db = LocalDatabase.forTesting(NativeDatabase.memory());
    sessions = SessionRepository(tokens);
    auth = AuthenticationCubit(sessions);
    vault = _Vault();
    final remote = UserRemoteDataSource(_Client(server.baseUri.toString(), tokens));
    final biometrics = BiometricServiceImpl(storage, vault);
    repository = UserRepositoryImpl(
      storage,
      remote,
      db,
      OutboxDao(db),
      tokens,
      sessionRepository: sessions,
      biometrics: biometrics,
    );
    login = BiometricLogin(biometrics, remote, auth, _Toggles());
  });

  tearDown(() async {
    await auth.close();
    sessions.close();
    await db.close();
    await server.close();
  });

  Future<void> signIn(String email) async {
    final user = (await repository.loginAndGetProfile(email: email, password: 'password123')).getOrThrow();
    auth.setAuthenticated(user.toCoreUser());
  }

  /// Whether the server still opens a session for [token].
  Future<bool> serverAccepts(String token) async {
    try {
      await UserRemoteDataSource(_Client(server.baseUri.toString(), TokenCache())).loginWithBiometricToken(token);
      return true;
    } on Exception {
      return false;
    }
  }

  /// Revoking is not awaited by the app.
  Future<void> expectRevoked(String token) async {
    for (var i = 0; i < 50 && await serverAccepts(token); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(await serverAccepts(token), isFalse);
  }

  test('on, log out, and sign back in with it', () async {
    await signIn('alice@example.com');
    expect((await login.enable()).getOrThrow(), isTrue);
    expect(await login.isEnabled(), isTrue);

    await repository.logout();
    expect(tokens.accessToken, isNull);

    final user = (await repository.loginWithBiometricToken(vault.secret!)).getOrThrow();
    expect(user.email, 'alice@example.com');
    expect(tokens.accessToken, isNotNull);
    expect(storage.values[StorageKey.outboxAccount], 'user:1');
  });

  test('a cancelled prompt leaves nothing on the device', () async {
    await signIn('alice@example.com');
    vault.refusal = const BiometricCancelledException();
    expect((await login.enable()).getOrThrow(), isFalse);
    expect(await login.isEnabled(), isFalse);
    expect(storage.values.containsKey(StorageKey.biometricEnrollment), isFalse);
  });

  test('a lock-out is a failure with its own code', () async {
    await signIn('alice@example.com');
    vault.refusal = const BiometricLockedOutException('x');
    final result = await login.enable();
    expect(result.when(success: (_) => null, failure: (f) => f.code), ApiCode.biometricLockedOut);
  });

  test('turning it off revokes it on the server', () async {
    await signIn('alice@example.com');
    await login.enable();
    final token = vault.secret!;
    expect(await serverAccepts(token), isTrue);

    await login.disable();
    expect(vault.secret, isNull);
    expect(await login.isEnabled(), isFalse);
    await expectRevoked(token);
  });

  test('turning it on again revokes the earlier one', () async {
    await signIn('alice@example.com');
    await login.enable();
    final first = vault.secret!;
    await login.enable();
    expect(vault.secret, isNot(first));
    await expectRevoked(first);
    expect(await serverAccepts(vault.secret!), isTrue);
  });

  test("someone else signing in ends the previous account's biometric login", () async {
    await signIn('alice@example.com');
    await login.enable();
    final alices = vault.secret!;
    await repository.logout();

    await signIn('bob@example.com');
    expect(vault.secret, isNull);
    expect(await login.isEnabled(), isFalse);
    await expectRevoked(alices);
  });

  test('the same account signing in with its password keeps it', () async {
    await signIn('alice@example.com');
    await login.enable();
    await repository.logout();
    await signIn('alice@example.com');
    expect(await login.isEnabled(), isTrue);
  });

  test('deleting the account ends it here and on the server', () async {
    await signIn('alice@example.com');
    await login.enable();
    final token = vault.secret!;
    expect((await repository.deleteAccount()).isSuccess, isTrue);
    expect(vault.secret, isNull);
    expect(await serverAccepts(token), isFalse);
  });

  test('a token the server refuses is forgotten, and the password is asked for', () async {
    await signIn('alice@example.com');
    await login.enable();
    await repository.logout();
    server.auth.revokeAll();

    final result = await repository.loginWithBiometricToken(vault.secret!);
    expect(result.when(success: (_) => null, failure: (f) => f.code), ApiCode.biometricNotSetUp);
    expect(vault.secret, isNull);
    expect(tokens.accessToken, isNull);
  });

  test('a server that cannot be reached keeps it for the next try', () async {
    await signIn('alice@example.com');
    await login.enable();
    await repository.logout();
    await server.close();

    expect((await repository.loginWithBiometricToken(vault.secret!)).isFailure, isTrue);
    expect(vault.secret, isNotNull);
  });

  test('needs a signed-in user', () async {
    expect((await login.enable()).isFailure, isTrue);
  });
}
