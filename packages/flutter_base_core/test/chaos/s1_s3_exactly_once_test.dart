import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_base_core/network/outbox_sync_worker.dart';
import 'package:flutter_base_core/storage/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

/// Money must move EXACTLY once no matter how the network misbehaves.
/// These run the real RestClient interceptor chain + real Drift outbox +
/// real OutboxSyncWorker against the stateful mock backend.
void main() {
  late ChaosHarness h;

  setUp(() async {
    h = await ChaosHarness.start();
    await h.login();
  });
  tearDown(() async => h.dispose());

  Future<void> drain() => h.worker.processOutbox();

  test('S1: response lost AFTER the server committed -> exactly one debit', () async {
    h.server.chaos.dropAfterCommitNext = 1;

    Object? clientSaw;
    try {
      final r = await h.postTransfer(amountMinor: 4200);
      clientSaw = 'HTTP ${r.statusCode} ${r.data}';
    } on DioException catch (e) {
      clientSaw = 'DioException(${e.type}, ${e.error.runtimeType})';
    }
    printOnFailure('S1 client observed: $clientSaw');

    // The app would now drain its outbox (connectivity event / periodic timer).
    await drain();

    expect(h.committedTransfers, 1, reason: 'never zero (lost) and never two (double charge)');
    expect(h.balance('acc_alice_usd'), 100000 - 4200);
    expect(h.balance('acc_bob_usd'), 500000 + 4200);
    expect(await h.outbox(), isEmpty, reason: 'nothing may be left dangling');
  });

  test('S2: transfers created OFFLINE are sent once, in order, when back online', () async {
    h.connectivity.setOnline(online: false);

    final queued = <int?>[];
    for (final amount in [100, 200, 300]) {
      queued.add((await h.postTransfer(amountMinor: amount)).statusCode);
    }
    expect(queued, everyElement(202), reason: 'accepted locally for later delivery');
    expect(h.committedTransfers, 0);
    expect(await h.outbox(), hasLength(3));

    h.connectivity.setOnline(online: true);
    await drain();

    expect(h.server.ledger.txns.map((t) => t.amountMinor), [100, 200, 300]);
    expect(h.balance('acc_alice_usd'), 100000 - 600);
    expect(await h.outbox(), isEmpty);
  });

  test('S2b: a full offline->online->offline->online cycle never duplicates', () async {
    h.connectivity.setOnline(online: false);
    await h.postTransfer(amountMinor: 111);
    h.connectivity.setOnline(online: true);
    await drain();
    h.connectivity.setOnline(online: false);
    await h.postTransfer(amountMinor: 222);
    h.connectivity.setOnline(online: true);
    await drain();
    await drain(); // an extra timer tick must be a no-op

    expect(h.server.ledger.txns.map((t) => t.amountMinor), [111, 222]);
    expect(await h.outbox(), isEmpty);
  });

  group('S3: app killed while an item was being sent', () {
    // A "kill" leaves the row in status `syncing`. A brand-new worker (the
    // process after restart) must pick it up and finish the job.
    Future<void> seedSyncingItem(String key, int amountMinor) {
      return h.db.outboxDao.insertItem(
        OutboxItemsCompanion(
          path: const Value('/v1/transfers'),
          method: const Value('POST'),
          payload: Value(jsonEncode(<String, dynamic>{
            'from_account_id': 'acc_alice_usd',
            'to_account_id': 'acc_bob_usd',
            'amount_minor': amountMinor,
          })),
          status: const Value('syncing'),
          idempotencyKey: Value(key),
          traceId: const Value('trace-crash'),
        ),
      );
    }

    test('S3a: killed BEFORE the request reached the server', () async {
      await seedSyncingItem('crash-a', 700);
      expect(h.committedTransfers, 0);

      final restarted = OutboxSyncWorker(h.db, h.client, h.connectivity);
      addTearDown(restarted.dispose);
      await restarted.processOutbox();

      expect(h.committedTransfers, 1, reason: 'the queued transfer must not be lost');
      expect(await h.outbox(), isEmpty);
    });

    test('S3b: killed AFTER the server committed but before the ack', () async {
      // The server already executed this key once.
      await h.dio.post<dynamic>(
        '/v1/transfers',
        data: <String, dynamic>{
          'from_account_id': 'acc_alice_usd',
          'to_account_id': 'acc_bob_usd',
          'amount_minor': 700,
        },
        options: Options(extra: <String, dynamic>{'idempotency_key': 'crash-b'}),
      );
      expect(h.committedTransfers, 1);
      await seedSyncingItem('crash-b', 700);

      final restarted = OutboxSyncWorker(h.db, h.client, h.connectivity);
      addTearDown(restarted.dispose);
      await restarted.processOutbox();

      expect(h.committedTransfers, 1, reason: 'the replay must not charge twice');
      expect(h.balance('acc_alice_usd'), 100000 - 700);
      expect(await h.outbox(), isEmpty, reason: 'and the item must be cleaned up');
    });
  });
}
