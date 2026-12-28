import 'dart:convert';
import 'dart:io';

import 'package:core_domain/core_domain.dart';
import 'package:core_global_states/token_cache.dart';
import 'package:core_network_api/i_rest_client.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:feature_auth/data/remote/user_remote_data_source.dart';
import 'package:feature_auth/data/repository/user_repository.dart';
import 'package:feature_auth/data/social_login.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_base_core/storage/database/app_database.dart' hide User;
import 'package:flutter_base_core/storage/database/daos/outbox_dao.dart';
import 'package:flutter_base_mock_server/mock_server.dart';
import 'package:flutter_base_testing/flutter_base_testing.dart';
import 'package:flutter_test/flutter_test.dart';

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

class _Provider implements SocialSignIn {
  _Provider(this.id, this._available);

  @override
  final String id;
  final Future<bool> Function() _available;

  @override
  String get name => id;
  @override
  Widget logo(BuildContext context) => const SizedBox();
  @override
  Future<bool> isAvailable() => _available();
  @override
  Future<SocialCredential?> authenticate() async => null;
  @override
  Future<void> signOut() async {}
}

void main() {
  late MockServer server;
  late InMemoryLocalStorage storage;
  late TokenCache tokens;
  late LocalDatabase db;
  late SocialLogin login;

  setUp(() async {
    HttpOverrides.global = null;
    server = await MockServer.start(
      config: const ServerConfig(requireHmac: false, requireApiKey: false),
    );
    storage = InMemoryLocalStorage();
    tokens = TokenCache();
    db = LocalDatabase.forTesting(NativeDatabase.memory());
    login = SocialLogin(
      SocialSignInProviders([
        _Provider('a', () async => true),
        _Provider('b', () async => false),
        _Provider('c', () async => throw StateError('no Play Services')),
        _Provider('d', () async => true),
      ]),
      UserRepositoryImpl(
        storage,
        UserRemoteDataSource(_Client(server.baseUri.toString(), tokens)),
        db,
        OutboxDao(db),
        tokens,
      ),
    );
  });
  tearDown(() async {
    await db.close();
    await server.close();
  });

  SocialCredential credential({
    String? email = 'mai@example.com',
    bool verified = true,
    String nonce = 'raw',
  }) => SocialCredential(
    provider: 'google',
    nonce: 'raw',
    idToken: server.identity.issue(
      'google',
      subject: 's-1',
      email: email,
      name: 'Mai',
      emailVerified: verified,
      nonce: sha256.convert(utf8.encode(nonce)).toString(),
    ),
  );

  test(
    'only the providers that work are offered, one that breaks is left out',
    () async {
      expect((await login.available()).map((p) => p.id), ['a', 'd']);
    },
  );

  test(
    'a first sign-in makes the account and opens a session like any other',
    () async {
      final user = (await login.signIn(
        credential(),
      )).when(success: (u) => u, failure: (f) => throw TestFailure('$f'));
      expect(user.name, 'Mai');
      expect(tokens.accessToken, isNotNull);
      expect(
        await storage.read<String>(StorageKey.userRefreshToken),
        isNotNull,
      );
      expect(
        await storage.read<String>(StorageKey.sessionSigningKey),
        isNotNull,
      );
      expect(
        await storage.read<String>(StorageKey.outboxAccount),
        'user:${user.id}',
      );
    },
  );

  test('a refusal says why, and leaves no session', () async {
    for (final (bad, code) in [
      (credential(nonce: 'other'), ApiCode.socialLoginRejected),
      (
        credential(email: 'alice@example.com', verified: false),
        ApiCode.socialAccountExists,
      ),
    ]) {
      final failure = (await login.signIn(
        bad,
      )).when(success: (_) => null, failure: (f) => f);
      expect(failure, isA<ServerFailure>());
      expect(failure!.code, code);
      expect(tokens.accessToken, isNull);
      expect(await storage.read<String>(StorageKey.userRefreshToken), isNull);
    }
  });
}
