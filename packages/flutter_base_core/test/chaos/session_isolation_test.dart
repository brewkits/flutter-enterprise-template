import 'dart:async';
import 'dart:typed_data';

import 'package:core_domain/domain/session_signing_key.dart';
import 'package:core_domain/storage/storage_key.dart';
import 'package:core_error/core_error.dart';
import 'package:core_network_api/base_remote_data_source.dart' show kOfflineCacheExtra;
import 'package:core_network_api/request_signing.dart';
import 'package:dio/dio.dart';
import 'package:flutter_base_core/network/i_token_refresher.dart';
import 'package:flutter_base_core/network/interceptor/offline_write_interceptor.dart';
import 'package:flutter_base_core/network/interceptor/refresh_token_interceptor.dart';
import 'package:flutter_base_core/network/interceptor/session_guard.dart';
import 'package:flutter_base_core/network/outbox_account.dart';
import 'package:flutter_base_core/network/outbox_notice.dart';
import 'package:flutter_base_core/network/outbox_sync_worker.dart';
import 'package:flutter_base_core/network/session_repository.dart';
import 'package:flutter_base_core/network/token_cache.dart';
import 'package:flutter_base_core/network/token_refresh_lease.dart';
import 'package:flutter_base_mock_server/mock_server.dart' show ServerConfig;
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

/// Holds back the first answer for [path] until [release] completes, or runs
/// [onRequest] before the request is sent.
class _GateAdapter implements HttpClientAdapter {
  _GateAdapter(this._inner, this.path, {this.fail = false});

  final HttpClientAdapter _inner;
  final String path;

  /// Ends the held request with a connection error instead of its answer.
  final bool fail;
  final reached = Completer<void>();
  final release = Completer<void>();

  /// The bearer token of every request sent to [path].
  final tokens = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (!options.path.contains(path)) return _inner.fetch(options, requestStream, cancelFuture);
    tokens.add('${options.headers['Authorization']}');
    final hold = !reached.isCompleted;
    if (hold && fail) {
      reached.complete();
      await release.future;
      throw DioException(requestOptions: options, type: DioExceptionType.connectionError);
    }
    final body = await _inner.fetch(options, requestStream, cancelFuture);
    if (hold) {
      reached.complete();
      await release.future;
    }
    return body;
  }

  @override
  void close({bool force = false}) => _inner.close(force: force);
}

class _Sink implements IOutboxNoticeSink {
  _Sink(this._onShow);
  final Future<void> Function() _onShow;

  @override
  Future<void> show(OutboxNotice notice) => _onShow();
}

class _Refresher implements ITokenRefresher {
  _Refresher(this._h);
  final ChaosHarness _h;

  @override
  Future<TokenPair> refresh() async {
    final token = await _h.storage.read<String>(StorageKey.userRefreshToken);
    if (token == null) throw UnauthorizedException();
    final response = await _h.dio.post<dynamic>(
      '/v1/auth/token/refresh',
      data: {'refresh_token': token, 'user_type': 'customer'},
      options: Options(extra: {kSignWithAppKeyExtra: true}),
    );
    final data = (response.data as Map)['data'] as Map;
    return TokenPair(
      accessToken: '${data['access_token']}',
      refreshToken: '${data['refresh_token']}',
      signingKey: SessionSigningKey.fromTokenPayload(data),
    );
  }
}

/// One user's requests, responses and queued writes never reach the next user
/// of the device, whatever was in flight when the first one logged out.
void main() {
  late ChaosHarness h;

  const alice = 'user:1';
  const bob = 'user:2';
  const queue = <String, dynamic>{'offline_write': true, OfflineWriteInterceptor.alwaysQueueExtra: true};
  const accounts = '/v1/wallet/accounts';

  setUp(() async => h = await ChaosHarness.start());
  tearDown(() => h.dispose());

  Future<void> logout() async {
    h.session.invalidate();
    await h.session.sessionEndSettled;
  }

  Future<void> switchToBob() async {
    await logout();
    await h.login('bob@example.com', bob);
  }

  _GateAdapter gate(String path, {bool fail = false}) {
    final adapter = _GateAdapter(h.dio.httpClientAdapter, path, fail: fail);
    h.dio.httpClientAdapter = adapter;
    return adapter;
  }

  Matcher sessionChanged() => throwsA(
    isA<DioException>()
        .having((e) => e.error, 'error', isA<SessionChangedException>())
        .having((e) => e.type, 'type', DioExceptionType.cancel),
  );

  test("an account switch during an outbox cycle leaves the first account's rows waiting", () async {
    final worker = OutboxSyncWorker(
      h.db,
      h.client,
      h.connectivity,
      account: OutboxAccount(h.storage, h.tokenCache),
      noticeSink: _Sink(switchToBob), // runs between the first row and the second
    );
    addTearDown(worker.dispose);
    await h.login('alice@example.com', alice);
    await h.postTransfer(
      extra: {
        ...queue,
        OfflineWriteInterceptor.noticeExtra: const OutboxNotice(title: 't', body: 'b'),
      },
    );
    await h.postTransfer(extra: queue);

    await worker.processOutbox();

    expect(h.committedTransfers, 1);
    final row = (await h.outbox()).single;
    expect((row.accountId, row.status, row.retryCount), (alice, 'pending', 0));

    await logout();
    await h.login('alice@example.com', alice);
    await worker.processOutbox();
    expect(h.committedTransfers, 2);
    expect(await h.outbox(), isEmpty);
  });

  test('a background isolate holds rows once the app signs in someone else', () async {
    await h.login('alice@example.com', alice);
    await h.postTransfer(extra: queue);
    // Its own token cache, the same storage. It has Alice's token in memory.
    final account = OutboxAccount(h.storage, TokenCache());
    expect(await account.active(), alice);

    await switchToBob();

    expect(await account.active(), isNull);
  });

  test('a row is not sent when storage names another account', () async {
    await h.login('alice@example.com', alice);
    await expectLater(
      h.postTransfer(extra: {SessionGuard.accountExtra: bob}),
      sessionChanged(),
    );
    expect(h.committedTransfers, 0);
  });

  test("a GET of the next user is not answered with the previous user's response", () async {
    await h.login('alice@example.com', alice);
    final held = gate(accounts);
    final alices = h.dio.get<dynamic>(accounts);
    await held.reached.future;
    await switchToBob();

    final bobs = await h.dio.get<dynamic>(accounts);
    held.release.complete();
    await alices;

    expect('${bobs.data}', isNot(contains('acc_alice')));
    expect('${bobs.data}', contains('acc_bob'));
  });

  test('a response that arrives after logout is not written to the offline cache', () async {
    await h.login('alice@example.com', alice);
    final held = gate(accounts);
    final alices = h.dio.get<dynamic>(accounts, options: Options(extra: {kOfflineCacheExtra: true}));
    await held.reached.future;
    await logout();
    held.release.complete();
    await alices;

    expect(await h.db.select(h.db.apiCacheEntries).get(), isEmpty);
  });

  test("a 401 for the previous user is not retried with the next user's token", () async {
    await h.login('alice@example.com', alice);
    h.server.auth.epoch++; // Alice's access token is rejected
    final held = gate(accounts);
    final alices = h.dio.get<dynamic>(accounts);
    final check = expectLater(alices, sessionChanged());
    await held.reached.future;
    await switchToBob();
    held.release.complete();
    await check;

    expect(held.tokens, hasLength(1));
    expect(h.tokenCache.isSessionEnded, isFalse, reason: 'Bob stays signed in');
    expect((await h.dio.get<dynamic>('/v1/cards')).statusCode, 200);
  });

  test("a network retry is not sent with the next user's token", () async {
    await h.login('alice@example.com', alice);
    final held = gate(accounts, fail: true);
    final check = expectLater(h.dio.get<dynamic>(accounts), sessionChanged());
    await held.reached.future;
    await switchToBob();
    held.release.complete();
    await check;

    expect(held.tokens, hasLength(1));
  });

  test('a write that fails after an account switch is queued for the user who made it', () async {
    await h.login('alice@example.com', alice);
    final held = gate('/v1/transfers', fail: true);
    final write = h.postTransfer();
    await held.reached.future;
    await switchToBob();
    held.release.complete();

    expect((await write).statusCode, 202);
    expect((await h.outbox()).single.accountId, alice);
  });

  test('a write refused with 401 after an account switch is queued for the user who made it', () async {
    await h.login('alice@example.com', alice);
    h.server.auth.epoch++;
    final held = gate('/v1/transfers');
    final write = h.postTransfer();
    await held.reached.future;
    await switchToBob();
    held.release.complete();

    expect((await write).statusCode, 202);
    expect((await h.outbox()).single.accountId, alice);
    expect(h.tokenCache.isSessionEnded, isFalse, reason: 'Bob stays signed in');
  });

  test('the write that finds out the session is over is queued, with what follows it, for its user', () async {
    await h.login('alice@example.com', alice);
    h.server.auth.revokeAll();
    const group = {'offline_write': true, OfflineWriteInterceptor.groupExtra: 'order-1'};
    expect((await h.postTransfer(extra: group)).statusCode, 202);
    expect(h.tokenCache.isSessionEnded, isTrue);
    // The payment of the same order, made before the login page is up.
    expect((await h.postTransfer(extra: group)).statusCode, 202);
    expect((await h.outbox()).map((r) => (r.accountId, r.status)), [(alice, 'pending'), (alice, 'pending')]);

    // A write of its own has no user to wait for.
    await expectLater(h.postTransfer(), throwsA(isA<DioException>()));
    expect(await h.outbox(), hasLength(2));
  });

  test('the same when its own token has expired, so that it is refused before it is sent', () async {
    await h.dispose();
    h = await ChaosHarness.start(config: const ServerConfig(accessTokenTtl: Duration(seconds: 1)));
    await h.login('alice@example.com', alice);
    h.server.auth.revokeAll();
    final sent = gate('/v1/transfers');
    const group = {'offline_write': true, OfflineWriteInterceptor.groupExtra: 'order-1'};
    expect((await h.postTransfer(extra: group)).statusCode, 202);
    expect(h.tokenCache.isSessionEnded, isTrue);
    expect((await h.postTransfer(extra: group)).statusCode, 202);
    expect((await h.outbox()).map((r) => (r.accountId, r.status)), [(alice, 'pending'), (alice, 'pending')]);
    expect(sent.tokens, isEmpty);
  });

  test('a write whose token cannot be refreshed right now is queued', () async {
    await h.login('alice@example.com', alice);
    h.server.auth.epoch++;
    final refresh = gate('/v1/auth/token/refresh', fail: true);
    final write = h.postTransfer();
    await refresh.reached.future;
    refresh.release.complete();
    expect((await write).statusCode, 202);
    expect((await h.outbox()).single.accountId, alice);
    expect(h.tokenCache.isSessionEnded, isFalse);
  });

  test('a queued row refused with 401 after logout waits for its user', () async {
    await h.login('alice@example.com', alice);
    await h.postTransfer(extra: queue);
    h.server.auth.epoch++;
    final worker = OutboxSyncWorker(h.db, h.client, h.connectivity, account: OutboxAccount(h.storage, h.tokenCache));
    addTearDown(worker.dispose);
    final held = gate('/v1/transfers');
    final cycle = worker.processOutbox();
    await held.reached.future;
    await logout();
    held.release.complete();
    await cycle;

    final row = (await h.outbox()).single;
    expect((row.accountId, row.status, row.retryCount), (alice, 'pending', 0));
  });

  test('a refresh rejected after an account switch does not end the next session', () async {
    await h.login('alice@example.com', alice);
    h.server.auth.epoch++;
    await h.storage.write(StorageKey.userRefreshToken, 'rt_revoked');
    final held = gate('/token/refresh');
    final check = expectLater(h.dio.get<dynamic>(accounts), throwsA(isA<DioException>()));
    await held.reached.future;
    await switchToBob();
    held.release.complete();
    await check;
    await h.session.sessionEndSettled;

    expect(h.tokenCache.isSessionEnded, isFalse);
    expect(await h.storage.read<String>(StorageKey.outboxAccount), bob);
    expect((await h.dio.get<dynamic>('/v1/cards')).statusCode, 200);
  });

  test('two isolates that need a refresh at once refresh one after the other', () async {
    await h.login('alice@example.com', alice);
    final stale = await h.storage.read<String>(StorageKey.userAccessToken);
    h.server.auth.epoch++;

    RefreshTokenInterceptor isolate(TokenCache cache) => RefreshTokenInterceptor(
      localStorage: h.storage,
      restClient: h.client,
      refresher: _Refresher(h),
      tokenCache: cache,
      sessionRepository: SessionRepository(cache),
      lease: TokenRefreshLease(h.db),
    );
    final caches = [TokenCache()..set(stale), TokenCache()..set(stale)];
    // The retry goes out through the harness's client, which keeps its own
    // (stale) token; only the refresh is under test here.
    await Future.wait([
      for (final cache in caches)
        (Dio(BaseOptions(baseUrl: h.server.baseUri.toString()))..interceptors.add(isolate(cache)))
            .get<dynamic>('/v1/cards', options: Options(headers: {'Authorization': 'Bearer $stale'}))
            .then<void>((_) {}, onError: (_) {}),
    ]);

    expect(h.server.auth.refreshCalls, 1, reason: 'the second one uses the tokens the first one stored');
    expect(caches.first.accessToken, caches.last.accessToken);
    expect(caches.first.accessToken, isNot(stale));
    expect(caches.first.accessToken, await h.storage.read<String>(StorageKey.userAccessToken));
    expect(caches.first.isSessionEnded || caches.last.isSessionEnded, isFalse);
  });

  test('an upload is sent whole again after a token refresh', () async {
    await h.login('alice@example.com', alice);
    h.server.auth.epoch++;
    final dio = h.client.getDio(isUpload: true);
    final bodies = <String>[];
    dio.httpClientAdapter = _RecordingAdapter(dio.httpClientAdapter, bodies);

    // The mock backend takes no multipart body: the second answer is an
    // error too, but the server's, not Dio's "already finalized".
    await expectLater(
      dio.post<dynamic>(
        '/v1/transfers',
        data: FormData.fromMap({
          'a': 'b',
          'f': MultipartFile.fromBytes([65, 66, 67], filename: 'x.bin'),
        }),
      ),
      throwsA(isA<DioException>().having((e) => e.type, 'type', DioExceptionType.badResponse)),
    );

    expect(bodies, hasLength(2));
    expect(bodies.first, contains('ABC'));
    expect(bodies.last, bodies.first, reason: 'same boundary, fields and file');
  });

  test('a body with one object in two places is signed as the server reads it', () async {
    await h.login('alice@example.com', alice);
    const address = {'city': 'HN'};
    final response = await h.dio.post<dynamic>(
      '/v1/transfers',
      data: {
        'from_account_id': 'acc_alice_usd',
        'to_account_id': 'acc_bob_usd',
        'amount_minor': 1,
        'billing': address,
        'shipping': address,
      },
    );
    expect(response.statusCode, 201);
  });
}

class _RecordingAdapter implements HttpClientAdapter {
  _RecordingAdapter(this._inner, this.bodies);
  final HttpClientAdapter _inner;
  final List<String> bodies;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final bytes = <int>[await for (final chunk in requestStream ?? const Stream<Uint8List>.empty()) ...chunk];
    bodies.add(String.fromCharCodes(bytes));
    return _inner.fetch(options, Stream.value(Uint8List.fromList(bytes)), cancelFuture);
  }

  @override
  void close({bool force = false}) => _inner.close(force: force);
}
