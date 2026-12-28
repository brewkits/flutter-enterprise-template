import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:core_network/outbox_purposes.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_base_core/network/interceptor/offline_write_interceptor.dart';
import 'package:flutter_base_core/network/outbox_account.dart';
import 'package:flutter_base_core/network/outbox_sync_worker.dart';
import 'package:flutter_base_core/storage/database/app_database.dart';
import 'package:flutter_base_core/storage/database/daos/outbox_dao.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

/// Counts what leaves the device for `/v1/transfers`. The first [failures]
/// requests end in a connection error; with [hold] the first one waits for
/// [release] before that.
class _Wire implements HttpClientAdapter {
  _Wire(this._inner, {this.failures = 0, this.hold = false});

  final HttpClientAdapter _inner;
  int failures;
  final bool hold;
  int sent = 0;
  final reached = Completer<void>();
  final release = Completer<void>();

  /// The first request was cancelled while it was out.
  bool cancelled = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (!options.path.contains('/v1/transfers')) return _inner.fetch(options, requestStream, cancelFuture);
    sent++;
    if (failures == 0) return _inner.fetch(options, requestStream, cancelFuture);
    failures--;
    if (!reached.isCompleted) {
      unawaited(cancelFuture?.then((_) => cancelled = true, onError: (_) => cancelled = true));
      reached.complete();
      if (hold) await release.future;
    }
    throw DioException(requestOptions: options, type: DioExceptionType.connectionError);
  }

  @override
  void close({bool force = false}) => _inner.close(force: force);
}

/// Once a user turned a purpose off, nothing of it leaves the device, whatever
/// was queued, waiting for a retry or being sent.
void main() {
  late ChaosHarness h;
  late OutboxPurposes purposes;
  late OutboxSyncWorker worker;
  late File file;

  const alice = 'user:1';
  const bob = 'user:2';
  const habits = 'habit-tracking';
  const queue = <String, dynamic>{'offline_write': true, OfflineWriteInterceptor.alwaysQueueExtra: true};
  const habit = <String, dynamic>{...queue, OfflineWriteInterceptor.purposeExtra: habits};
  const direct = <String, dynamic>{'offline_write': true, OfflineWriteInterceptor.purposeExtra: habits};

  setUp(() async {
    final dir = await Directory.systemTemp.createTemp('outbox_purposes');
    addTearDown(() => dir.delete(recursive: true));
    file = File('${dir.path}/db.sqlite');
    h = await ChaosHarness.start(database: NativeDatabase(file));
    addTearDown(h.dispose);
    h.worker.dispose();
    final account = OutboxAccount(h.storage, h.tokenCache);
    purposes = OutboxPurposes(h.db, account: account);
    worker = OutboxSyncWorker(h.db, h.client, h.connectivity, account: account);
    addTearDown(worker.dispose);
    await h.login('alice@example.com', alice);
  });

  _Wire wire({int failures = 0, bool hold = false}) {
    final wire = _Wire(h.dio.httpClientAdapter, failures: failures, hold: hold);
    h.dio.httpClientAdapter = wire;
    return wire;
  }

  Matcher refused() => throwsA(
    isA<DioException>()
        .having((e) => e.error, 'error', isA<OutboxPurposeOffException>())
        .having((e) => e.type, 'type', DioExceptionType.cancel),
  );

  test('what was queued is not sent, and what was queued behind it is', () async {
    final out = wire();
    await h.postTransfer(extra: habit);
    await h.postTransfer(extra: habit);
    await h.postTransfer(extra: queue);

    expect(await purposes.turnOff(habits), 2);
    await worker.processOutbox();

    expect(out.sent, 1);
    expect(h.committedTransfers, 1);
    expect(await h.outbox(), isEmpty);
  });

  test('a new request is refused and not kept, whether it would be queued or sent', () async {
    await purposes.turnOff(habits);
    final out = wire();

    await expectLater(h.postTransfer(extra: habit), refused());
    await expectLater(h.postTransfer(extra: direct), refused());
    await expectLater(
      h.postTransfer(extra: {OfflineWriteInterceptor.purposeExtra: habits}),
      refused(),
    );

    expect(out.sent, 0);
    expect(await h.outbox(), isEmpty);

    await purposes.turnOn(habits);
    await h.postTransfer(extra: direct);
    expect(h.committedTransfers, 1);
  });

  test('a request that is being sent is cancelled and cannot come back', () async {
    await h.postTransfer(extra: habit);
    await h.postTransfer(extra: queue);
    final out = wire(failures: 1, hold: true);
    final cycle = worker.processOutbox();
    await out.reached.future;

    await purposes.turnOff(habits);
    await cycle.timeout(const Duration(seconds: 5));

    expect(out.cancelled, isTrue);
    expect(out.sent, 2, reason: 'the cancelled one, and the row behind it in the same cycle');
    expect(h.committedTransfers, 1);
    out.release.complete();
    await worker.processOutbox();
    expect(out.sent, 2);
    expect(await h.outbox(), isEmpty);
  });

  test('a direct request that fails after the switch is not queued', () async {
    final out = wire(failures: 1, hold: true);
    final request = h.postTransfer(extra: direct);
    final failed = expectLater(request, throwsA(isA<DioException>()));
    await out.reached.future;

    await purposes.turnOff(habits);
    out.release.complete();
    await failed;

    expect(await h.outbox(), isEmpty);
    expect(out.sent, 1);
  });

  // The app turns it off while the background isolate waits to retry. That
  // isolate has a database object of its own and hears of nothing.
  for (final (name, onAgain) in [('off', false), ('off and on again', true)]) {
    test('another isolate does not retry a request turned $name', () async {
      final app = LocalDatabase.forTesting(NativeDatabase(file));
      addTearDown(app.close);
      final inApp = OutboxPurposes(app, account: OutboxAccount(h.storage, h.tokenCache));
      await h.postTransfer(extra: habit);
      final out = wire(failures: 1);
      final cycle = worker.processOutbox();
      await out.reached.future;

      await inApp.turnOff(habits);
      if (onAgain) await inApp.turnOn(habits);
      await cycle.timeout(const Duration(seconds: 20));

      expect(out.sent, 1, reason: 'only the attempt made before the switch');
      expect(h.committedTransfers, 0);
      expect(await h.outbox(), isEmpty);
    });
  }

  test('it stays off after a logout, and only for the account that chose it', () async {
    await h.postTransfer(extra: habit);
    h.session.invalidate();
    await h.session.sessionEndSettled;
    await h.login('bob@example.com', bob);
    expect(await purposes.turnOff(habits), 0, reason: "Alice's row is not Bob's to remove");
    await purposes.turnOn(habits);
    expect(await h.outbox(), hasLength(1));

    h.session.invalidate();
    await h.session.sessionEndSettled;
    await h.login('alice@example.com', alice);
    await purposes.turnOff(habits);
    h.session.invalidate();
    await h.session.sessionEndSettled;
    await h.db.clearSessionData();

    // Signed out: refused as well, rather than sent without a token.
    await expectLater(purposes.turnOff(habits), throwsStateError);
    await expectLater(h.postTransfer(extra: direct), refused());

    await h.login('bob@example.com', bob);
    expect(await purposes.isOff(habits), isFalse);
    h.session.invalidate();
    await h.session.sessionEndSettled;
    await h.login('alice@example.com', alice);
    expect(await purposes.isOff(habits), isTrue);
  });

  test("a refused row does not cancel another account's rows of the same group", () async {
    const group = <String, dynamic>{...queue, OfflineWriteInterceptor.groupExtra: 'g'};
    await h.postTransfer(extra: group, amountMinor: -1);
    h.session.invalidate();
    await h.session.sessionEndSettled;
    await h.login('bob@example.com', bob);
    await h.postTransfer(extra: group);
    h.session.invalidate();
    await h.session.sessionEndSettled;
    await h.login('alice@example.com', alice);

    await worker.processOutbox();

    expect([for (final r in await h.outbox()) (r.accountId, r.status)], [(alice, 'rejected'), (bob, 'pending')]);
  });

  test('a purpose that is not a String is refused, not sent unchecked', () async {
    final out = wire();
    await expectLater(
      h.postTransfer(extra: {OfflineWriteInterceptor.purposeExtra: 7}),
      throwsA(isA<DioException>().having((e) => e.error, 'error', isArgumentError)),
    );
    expect(out.sent, 0);
  });
}
