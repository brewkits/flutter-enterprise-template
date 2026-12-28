@Tags(['own-process'])
@Timeout(Duration(minutes: 3))
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:core_domain/storage/storage_key.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_base_core/network/outbox_account.dart';
import 'package:flutter_base_core/network/outbox_sync_worker.dart';
import 'package:flutter_base_core/storage/database/app_database.dart';
import 'package:flutter_base_mock_server/mock_server.dart';
import 'package:flutter_test/flutter_test.dart';

import '../chaos/support/harness.dart';
import 'support/app_files.dart';

/// The system kills apps without a word: no `finally`, no `dispose`. Here the
/// app runs in a process of its own (support/doomed_app.dart), is ended with
/// SIGKILL at the worst moment, and starts again from the files it left.
///
/// A killed upgrade of the database is in
/// ../storage/database/migration_interrupted_test.dart.
void main() {
  late AppFiles files;

  setUp(() async {
    files = AppFiles(await Directory.systemTemp.createTemp('app_killed'));
    addTearDown(() => files.dir.delete(recursive: true));
  });

  Future<ChaosHarness> launch(MockServer server) async {
    final app = await ChaosHarness.start(
      remoteServer: server.baseUri,
      database: files.database(),
      storage: files.storage(),
    );
    app.server = server;
    final token = await app.storage.read<String>(StorageKey.userAccessToken);
    if (token != null) app.tokenCache.set(token);
    return app;
  }

  OutboxSyncWorker workerOf(ChaosHarness app) => OutboxSyncWorker(
    app.db,
    app.client,
    app.connectivity,
    account: OutboxAccount(app.storage, app.tokenCache),
  );

  /// First run: signs in, and queues a transfer when asked.
  Future<void> firstRun(MockServer server, {bool withQueuedTransfer = false}) async {
    final app = await launch(server);
    await app.login('alice@example.com', 'user:1');
    if (withQueuedTransfer) {
      await app.db.outboxDao.insertItem(
        OutboxItemsCompanion(
          path: const Value('/v1/transfers'),
          method: const Value('POST'),
          payload: Value(jsonEncode({
            'from_account_id': 'acc_alice_usd',
            'to_account_id': 'acc_bob_usd',
            'amount_minor': 700,
          })),
          status: const Value('pending'),
          idempotencyKey: const Value('killed-transfer'),
          accountId: const Value('user:1'),
        ),
      );
    }
    app.worker.dispose();
    await app.db.close();
  }

  /// Runs [scenario] in its own process and kills it while the server holds
  /// [route], before or after processing it.
  Future<void> runAndKill(
    MockServer server,
    String scenario, {
    required String route,
    required bool processed,
  }) async {
    final appPid = Completer<int>();
    final reached = Completer<void>();
    final killed = Completer<void>();
    final killAfterProcessing = processed;
    server.chaos.gate = (r, {required processed}) async {
      if (r != route || processed != killAfterProcessing) return;
      if (!reached.isCompleted) reached.complete();
      await killed.future;
      // A request that never got in, from a client that is gone.
      if (!processed) throw ApiFailure(503, 'syst.503', 'not processed');
    };

    // This suite runs in flutter_tester, inside the SDK it belongs to.
    final sdk = Platform.resolvedExecutable.split('/bin/cache/').first;
    final process = await Process.start(
      '$sdk/bin/flutter',
      ['test', '--no-pub', 'test/crash/support/doomed_app.dart'],
      environment: {
        'CRASH_DIR': files.dir.path,
        'CRASH_SERVER': '${server.baseUri}',
        'CRASH_SCENARIO': scenario,
      },
    );
    final output = StringBuffer();
    void listen(Stream<List<int>> stream) => stream.transform(utf8.decoder).listen((text) {
      output.write(text);
      final match = RegExp(r'APP_PID:(\d+)').firstMatch('$output');
      if (match != null && !appPid.isCompleted) appPid.complete(int.parse(match[1]!));
    });
    listen(process.stdout);
    listen(process.stderr);

    try {
      await reached.future.timeout(
        const Duration(seconds: 90),
        onTimeout: () => fail('the app never reached $route:\n$output'),
      );
      expect(Process.killPid(await appPid.future, ProcessSignal.sigkill), isTrue);
      await process.exitCode;
    } finally {
      process.kill();
      killed.complete();
      server.chaos.gate = null;
    }
  }

  group('while refreshing the token', () {
    Future<MockServer> serverWithExpiredToken({Duration grace = Duration.zero}) async {
      final server = await MockServer.start(config: ServerConfig(refreshReuseGrace: grace));
      addTearDown(server.close);
      await firstRun(server);
      server.auth.epoch++;
      return server;
    }

    const refresh = 'POST /v1/auth/token/refresh';

    test('before the server saw it: the next start waits out the dead lease and refreshes', () async {
      final server = await serverWithExpiredToken();
      await runAndKill(server, 'request', route: refresh, processed: false);

      final app = await launch(server);
      addTearDown(app.db.close);
      final r = await app.dio.get<dynamic>('/v1/wallet/accounts');
      expect(r.statusCode, 200);
      app.worker.dispose();
    });

    test('after the server exchanged the token: with the recommended grace the user stays signed in', () async {
      final server = await serverWithExpiredToken(grace: const Duration(minutes: 5));
      await runAndKill(server, 'request', route: refresh, processed: true);

      final app = await launch(server);
      addTearDown(app.db.close);
      expect((await app.dio.get<dynamic>('/v1/wallet/accounts')).statusCode, 200);
      app.worker.dispose();
    });

    test('the same without it: signed out cleanly, not stuck; signing in again works', () async {
      final server = await serverWithExpiredToken();
      await runAndKill(server, 'request', route: refresh, processed: true);

      final app = await launch(server);
      addTearDown(app.db.close);
      await expectLater(app.dio.get<dynamic>('/v1/wallet/accounts'), throwsA(isA<DioException>()));
      await app.login('alice@example.com', 'user:1');
      expect((await app.dio.get<dynamic>('/v1/wallet/accounts')).statusCode, 200);
      app.worker.dispose();
    });
  });

  group('while sending a queued transfer', () {
    for (final processed in [false, true]) {
      test('${processed ? 'after' : 'before'} the server carried it out: the money moves exactly once', () async {
        final server = await MockServer.start();
        addTearDown(server.close);
        await firstRun(server, withQueuedTransfer: true);
        await runAndKill(server, 'outbox', route: 'POST /v1/transfers', processed: processed);
        expect(server.ledger.txns, hasLength(processed ? 1 : 0));

        final app = await launch(server);
        addTearDown(app.db.close);
        final row = (await app.outbox()).single;
        expect(row.status, 'syncing', reason: 'left behind by the killed process');
        // Its claim is good for minutes, in case that worker is alive. Move
        // the clock on instead of waiting.
        await app.db.customStatement('UPDATE outbox_items SET locked_until = 0');

        final worker = workerOf(app);
        await worker.processOutbox();
        worker.dispose();
        app.worker.dispose();
        expect(server.ledger.txns, hasLength(1));
        expect(server.ledger.accounts['acc_alice_usd']!.balanceMinor, 100000 - 700);
        expect(await app.outbox(), isEmpty);
      });
    }
  });
}
