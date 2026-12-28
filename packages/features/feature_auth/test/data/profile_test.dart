import 'dart:convert';

import 'package:core_domain/core_domain.dart';
import 'package:core_global_states/token_cache.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:feature_auth/data/remote/user_remote_data_source.dart';
import 'package:feature_auth/data/repository/user_repository.dart';
import 'package:flutter_base_core/storage/database/app_database.dart' hide User;
import 'package:flutter_base_core/storage/database/daos/outbox_dao.dart';
import 'package:flutter_base_testing/flutter_base_testing.dart';
import 'package:flutter_test/flutter_test.dart';

/// The profile and password-reset calls, on the real data source, storage
/// format and database; only the server is a stub.
void main() {
  late InMemoryLocalStorage storage;
  late TokenCache tokens;
  late LocalDatabase db;
  late OutboxDao outbox;
  late StubRestClient server;
  late UserRepositoryImpl repository;
  late Object? Function(RequestOptions) answer;
  var status = 200;

  UserRepositoryImpl build() => UserRepositoryImpl(storage, UserRemoteDataSource(server), db, outbox, tokens);

  setUp(() {
    status = 200;
    answer = (_) => {'data': null};
    storage = InMemoryLocalStorage();
    tokens = TokenCache();
    db = LocalDatabase.forTesting(NativeDatabase.memory());
    outbox = OutboxDao(db);
    server = StubRestClient(
      (request) => Response(requestOptions: request, statusCode: status, data: answer(request)),
    );
    repository = build();
  });
  tearDown(() => db.close());

  Map<String, Object?> user(String name) => {'id': 42, 'name': name, 'email': 'an@example.com'};
  Future<void> stored(String name) => storage.write(StorageKey.userInfo, jsonEncode(user(name)));
  Future<String?> storedName() async {
    final json = await storage.read<String>(StorageKey.userInfo);
    return json == null ? null : (jsonDecode(json) as Map)['name'] as String?;
  }

  test('the stored user is refreshed from the server, once', () async {
    await stored('Old');
    answer = (_) => {'data': user('New')};
    expect((await repository.getCurrentUser()).getOrThrow()?.name, 'New');
    expect((await repository.getCurrentUser()).getOrThrow()?.name, 'New');
    expect(await storedName(), 'New');
    expect(server.requests, hasLength(1));
    expect(server.requests.single.path, endsWith('/42'));
  });

  test('without the server, or with an answer of the wrong shape, the stored user stays', () async {
    await stored('Old');
    status = 500;
    expect((await repository.getCurrentUser()).getOrThrow()?.name, 'Old');
    status = 200;
    answer = (_) => {'data': [1, 2]};
    expect((await build().getCurrentUser()).getOrThrow()?.name, 'Old');
    expect(await storedName(), 'Old');
  });

  test('nobody stored: nobody signed in, and the server is not asked', () async {
    expect((await repository.getCurrentUser()).getOrThrow(), isNull);
    expect(server.requests, isEmpty);
  });

  test('a stored user that cannot be read is dropped', () async {
    for (final broken in ['{', '[]', '{"id":"x"}']) {
      await storage.write(StorageKey.userInfo, broken);
      expect((await repository.getLocalUser()).getOrThrow(), isNull, reason: broken);
      expect(await storage.read<String>(StorageKey.userInfo), isNull);
    }
  });

  test('a profile update sends the fields and keeps what the server made of them', () async {
    answer = (_) => {'data': user('An')};
    final updated = await repository.updateProfile(42, fields: {'name': ' an '});
    expect(updated.getOrThrow().name, 'An');
    expect(server.requests.single.data, {'name': ' an '});
    expect(await storedName(), 'An');

    status = 422;
    expect((await repository.updateProfile(42, fields: {'name': ''})).isSuccess, isFalse);
    expect(await storedName(), 'An');
  });

  test('an update made offline shows at once and waits in the queue', () async {
    answer = (_) => {'data': user('An')};
    await repository.updateProfile(42, fields: {'name': 'An'});
    tokens.set('token');
    await storage.write(StorageKey.outboxAccount, 'user:42');

    (await repository.updateProfileOffline(42, fields: {'name': 'Bình'})).getOrThrow();
    expect(await storedName(), 'Bình');
    expect((await repository.getCurrentUser()).getOrThrow()?.name, 'Bình');
    final row = (await outbox.getItemsByStatus('pending')).single;
    expect((row.method, row.payload, row.accountId), ('PUT', '{"name":"Bình"}', 'user:42'));
    expect(row.idempotencyKey, isNotEmpty);
  });

  test('a password reset asks for a code, checks it, and ends the session here', () async {
    await storage.write(StorageKey.userAccessToken, 'old');
    (await repository.sendConfirmationCode('an+x@example.com')).getOrThrow();
    expect(server.requests.last.uri.toString(), contains('an%2Bx%40example.com'));
    (await repository.verifyOtp(email: 'an@example.com', otpCode: '123456')).getOrThrow();
    expect('${server.requests.last.data}', contains('123456'));

    status = 400;
    expect(
      (await repository.resetPassword(email: 'an@example.com', otp: '1', newPassword: 'n')).isSuccess,
      isFalse,
    );
    expect(await storage.read<String>(StorageKey.userAccessToken), 'old');

    status = 200;
    (await repository.resetPassword(email: 'an@example.com', otp: '123456', newPassword: 'New#123')).getOrThrow();
    expect(await storage.read<String>(StorageKey.userAccessToken), isNull);
  });

  test('the access token is stored and used from then on', () async {
    (await repository.setUserAccessToken('t')).getOrThrow();
    expect((await repository.getUserAccessToken()).getOrThrow(), 't');
    expect(tokens.accessToken, 't');
  });
}
