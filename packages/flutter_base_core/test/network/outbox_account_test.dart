import 'package:core_domain/storage/storage_key.dart';
import 'package:core_network_api/base_remote_data_source.dart' show kOfflineCacheExtra;
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_base_core/network/interceptor/offline_write_interceptor.dart';
import 'package:flutter_base_core/network/outbox_account.dart';
import 'package:flutter_base_core/network/outbox_monitor.dart';
import 'package:flutter_base_core/network/outbox_sync_worker.dart';
import 'package:flutter_base_core/storage/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

import '../chaos/support/harness.dart';

/// Queued writes belong to the account that made them, and a session that
/// ends — whoever ends it — leaves none of that account's tokens behind.
/// Real RestClient, outbox, worker and mock backend (see ChaosHarness).
void main() {
  late ChaosHarness h;
  late OutboxSyncWorker worker;

  const alice = 'user:1';
  const bob = 'user:2';
  const queueAlways = <String, dynamic>{
    'offline_write': true,
    OfflineWriteInterceptor.alwaysQueueExtra: true,
  };

  setUp(() async {
    h = await ChaosHarness.start();
    worker = OutboxSyncWorker(
      h.db,
      h.client,
      h.connectivity,
      account: OutboxAccount(h.storage, h.tokenCache),
    );
  });

  tearDown(() async {
    worker.dispose();
    await h.dispose();
  });

  Future<void> serverEndsTheSession() async {
    h.server.auth.epoch++; // every access token is now rejected
    await h.storage.write(StorageKey.userRefreshToken, 'rt_revoked');
    await expectLater(h.dio.get<dynamic>('/v1/cards'), throwsA(isA<DioException>()));
    await h.session.sessionEndSettled;
  }

  Future<void> logout() async {
    h.session.invalidate();
    await h.session.sessionEndSettled;
  }

  test(
      'a write queued by an account whose session the server ended is not sent '
      "with the next account's token, and goes out when that account signs in again",
      () async {
    await h.login('alice@example.com', alice);
    final queued = await h.postTransfer(extra: queueAlways);
    expect(queued.statusCode, 202);
    expect((await h.outbox()).single.accountId, alice);

    await serverEndsTheSession();
    expect(await h.storage.read<String>(StorageKey.outboxAccount), isNull);

    await h.login('bob@example.com', bob);
    await worker.processOutbox();
    expect(h.committedTransfers, 0, reason: "Alice's transfer must not go out as Bob");
    final held = (await h.outbox()).single;
    expect(held.status, 'pending');
    expect(held.retryCount, 0);

    await logout();
    await h.login('alice@example.com', alice);
    await worker.processOutbox();
    expect(h.committedTransfers, 1);
    expect(await h.outbox(), isEmpty);
  });

  test('nothing is sent, and no retry is spent, while no one is signed in', () async {
    await h.login('alice@example.com', alice);
    await h.postTransfer(extra: queueAlways);
    await logout();

    await worker.processOutbox();

    expect(h.committedTransfers, 0);
    final row = (await h.outbox()).single;
    expect(row.status, 'pending');
    expect(row.retryCount, 0);
  });

  test('a write made while no one is signed in is not queued for anyone', () async {
    await h.login('alice@example.com', alice);
    await logout();

    await expectLater(h.postTransfer(extra: queueAlways), throwsA(isA<DioException>()));

    expect(await h.outbox(), isEmpty);
  });

  test('a session that never said who it is gets an account of its own', () async {
    await h.login(); // no account recorded
    await h.postTransfer(extra: queueAlways);

    final account = (await h.outbox()).single.accountId;
    expect(account, startsWith('session:'));
    expect(await h.storage.read<String>(StorageKey.outboxAccount), account);

    await worker.processOutbox();
    expect(h.committedTransfers, 1);
  });

  test(
      'a session ended by a SessionExpiredEffect leaves no token, user or '
      'cached response behind, and keeps the queued writes', () async {
    await h.login('alice@example.com', alice);
    await h.storage.write(StorageKey.userInfo, '{"id":1}');
    await h.dio.get<dynamic>(
      '/v1/wallet/accounts',
      options: Options(extra: {kOfflineCacheExtra: true}),
    );
    await h.postTransfer(extra: queueAlways);
    expect(await h.db.select(h.db.apiCacheEntries).get(), isNotEmpty);

    // What BasePageState does on a SessionExpiredEffect.
    await logout();

    for (final key in [
      StorageKey.userAccessToken,
      StorageKey.userRefreshToken,
      StorageKey.sessionSigningKey,
      StorageKey.userInfo,
      StorageKey.outboxAccount,
    ]) {
      expect(await h.storage.read<String>(key), isNull, reason: key.name);
    }
    expect(await h.db.select(h.db.apiCacheEntries).get(), isEmpty);
    expect(await h.outbox(), hasLength(1));
  });

  test('logout clears the session data but keeps the queued writes, and gives '
      'unowned rows to the account logging out', () async {
    await h.login('alice@example.com', alice);
    await h.dio.get<dynamic>(
      '/v1/wallet/accounts',
      options: Options(extra: {kOfflineCacheExtra: true}),
    );
    await h.postTransfer(extra: queueAlways);
    // A row from before accounts were recorded.
    await h.db.outboxDao.insertItem(
      OutboxItemsCompanion.insert(path: '/v1/legacy', method: 'POST'),
    );

    expect(await h.db.outboxDao.assignUnowned(alice), 1);
    await h.db.clearSessionData();

    expect(await h.db.select(h.db.apiCacheEntries).get(), isEmpty);
    final rows = await h.outbox();
    expect(rows, hasLength(2));
    expect(rows.map((r) => r.accountId), everyElement(alice));
  });

  test("the outbox monitor shows only the signed-in account's rows", () async {
    Future<void> park(String account) => h.db.outboxDao.insertItem(
          OutboxItemsCompanion.insert(
            path: '/v1/transfers',
            method: 'POST',
            payload: Value('{"note":"$account"}'),
            status: const Value('dead_letter'),
            accountId: Value(account),
          ),
        );
    await park(alice);
    await park(bob);
    final monitor = OutboxMonitor(h.db, account: OutboxAccount(h.storage, h.tokenCache));

    await h.login('bob@example.com', bob);
    final seen = await monitor.getAttention();
    expect(seen.map((i) => i.payload), ['{"note":"$bob"}']);
    expect(await monitor.getDeadLetterCount(), 1);

    await monitor.purgeAll(); // only Bob's
    expect((await h.outbox()).single.accountId, alice);

    await logout();
    expect(await monitor.getAttention(), isEmpty, reason: 'nobody signed in');
  });
}
