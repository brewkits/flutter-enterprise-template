import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:feature_cockpit/data/mock_control_client.dart';
import 'package:feature_cockpit/data/outbox_feed.dart';
import 'package:feature_cockpit/domain/cockpit_models.dart';
import 'package:feature_cockpit/presentation/cockpit_cubit.dart';
import 'package:flutter_base_core/storage/database/app_database.dart';
import 'package:flutter_base_mock_server/mock_server.dart';
import 'package:flutter_test/flutter_test.dart';

/// The cockpit against the real mock server and a real outbox database.
void main() {
  late MockServer server;
  late LocalDatabase db;
  late DioMockControlClient control;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = null;
    server = await MockServer.start();
    db = LocalDatabase.forTesting(NativeDatabase.memory());
    control = DioMockControlClient.withDio(Dio(BaseOptions(baseUrl: server.baseUri.toString())));
  });
  tearDown(() async {
    await db.close();
    await server.close();
  });

  test('a preset switches the fault on, and reset switches it off', () async {
    final lost = ChaosPreset.all.firstWhere((p) => p.id == 'lost_response');
    await control.apply(lost.chaos);
    expect(server.chaos.dropAfterCommitNext, 1);
    expect((await control.snapshot()).chaos, {'drop_after_commit_next': 1});

    await control.apply(ChaosPreset.reset.chaos);
    expect(server.chaos.dropAfterCommitNext, 0);
    expect((await control.snapshot()).chaos, isEmpty);
  });

  test('every preset is accepted by the mock server', () async {
    for (final p in ChaosPreset.all) {
      await control.apply(p.chaos);
    }
    final active = (await control.snapshot()).chaos;
    expect(active.keys, containsAll(['drop_after_commit_next', 'fail_next', 'latency_ms', 'clock_skew_ms', 'corrupt_module_next']));
  });

  test('money is conserved after payments; a ledger that lost money says so', () async {
    var snap = await control.snapshot();
    expect(snap.moneyConserved, isTrue);
    expect(snap.totals['VND'], greaterThan(0));

    server.ledger.accounts['acc_bob_vnd']!.balanceMinor -= 1000;
    snap = await control.snapshot();
    expect(snap.moneyConserved, isFalse);
  });

  test('the cubit shows the outbox live and reads the server while open', () async {
    final cubit = CockpitCubit(control, DaoOutboxFeed(db.outboxDao), refreshEvery: const Duration(milliseconds: 50))..start();
    addTearDown(cubit.close);

    await db.outboxDao.insertItem(
      OutboxItemsCompanion.insert(
        path: '/v1/shop/orders',
        method: 'POST',
        status: const Value('failed'),
        retryCount: const Value(2),
        groupKey: const Value('order-1'),
        lastError: const Value('connectionError'),
      ),
    );
    final withRow = await cubit.stream.firstWhere((s) => s.outbox.isNotEmpty).timeout(const Duration(seconds: 5));
    expect(withRow.outbox.single.group, 'order-1');
    expect(withRow.outboxByStatus, {'failed': 1});

    await cubit.openPanel();
    expect(cubit.state.server, isNotNull);
    await server.dropStreams(); // counted by the server
    await cubit.apply(ChaosPreset.all.firstWhere((p) => p.id == 'server_errors'));
    expect(cubit.state.applied, 'server_errors');
    expect(cubit.state.applyFailed, isFalse);
    expect(cubit.state.server!.chaos['fail_next'], 3);

    cubit.closePanel();
    expect(cubit.state.open, isFalse);
  });

  test('without a mock server the cockpit says so instead of failing', () async {
    final cubit = CockpitCubit(control, DaoOutboxFeed(db.outboxDao), refreshEvery: const Duration(hours: 1))..start();
    addTearDown(cubit.close);
    await server.close();

    await cubit.openPanel();
    expect(cubit.state.reachable, isFalse);
    await cubit.apply(ChaosPreset.reset);
    expect(cubit.state.applyFailed, isTrue);
    cubit.closePanel();
    server = await MockServer.start(); // for tearDown
  });
}
