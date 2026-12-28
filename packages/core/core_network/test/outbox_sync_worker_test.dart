import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:core_network/outbox_notice.dart';
import 'package:core_network/outbox_sync_worker.dart';
import 'package:core_network_api/i_rest_client.dart';
import 'package:core_storage/database/app_database.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockRestClient extends Mock implements IRestClient {}

class MockDio extends Mock implements Dio {}

class MockConnectivity extends Mock implements Connectivity {}

class _ZeroRandom implements Random {
  @override
  int nextInt(int max) => 0;
  @override
  double nextDouble() => 0;
  @override
  bool nextBool() => false;
}

class _RecordingSink implements IOutboxNoticeSink {
  final shown = <OutboxNotice>[];
  bool fail = false;

  @override
  Future<void> show(OutboxNotice notice) async {
    if (fail) throw StateError('no permission');
    shown.add(notice);
  }
}

/// Outbox lifecycle on a real (in-memory) database: claim with a lease,
/// success / permanent failure / transient retry / dead letter, delivery
/// order, undecodable rows, and two workers sharing one database the way the
/// app and the background task do.
void main() {
  late LocalDatabase db;
  late MockRestClient restClient;
  late MockDio dio;
  late MockConnectivity connectivity;
  final workers = <OutboxSyncWorker>[];

  setUpAll(() {
    registerFallbackValue(Options());
  });

  setUp(() {
    db = LocalDatabase.forTesting(NativeDatabase.memory());
    restClient = MockRestClient();
    dio = MockDio();
    connectivity = MockConnectivity();
    when(() => restClient.getDio()).thenReturn(dio);
    when(() => connectivity.onConnectivityChanged).thenAnswer((_) => const Stream.empty());
  });

  tearDown(() async {
    for (final w in workers) {
      w.dispose();
    }
    workers.clear();
    await db.close();
  });

  OutboxSyncWorker newWorker({IOutboxNoticeSink? sink, Random? random}) {
    final w = OutboxSyncWorker(db, restClient, connectivity, noticeSink: sink, random: random);
    workers.add(w);
    return w;
  }

  Future<int> queue({
    String path = '/v1/profile',
    String method = 'POST',
    String? payload = '{"name":"Alice"}',
    String status = 'pending',
    int retryCount = 0,
    DateTime? nextRetryAt,
    String? lockedBy,
    DateTime? lockedUntil,
    String? queryParameters,
    String? headers,
    String? groupKey,
    String? notice,
  }) {
    return db.outboxDao.insertItem(
      OutboxItemsCompanion.insert(
        path: path,
        method: method,
        payload: Value(payload),
        status: Value(status),
        retryCount: Value(retryCount),
        nextRetryAt: Value(nextRetryAt),
        idempotencyKey: const Value('idem-1'),
        traceId: const Value('trace-1'),
        lockedBy: Value(lockedBy),
        lockedUntil: Value(lockedUntil),
        queryParameters: Value(queryParameters),
        headers: Value(headers),
        groupKey: Value(groupKey),
        notice: Value(notice),
      ),
    );
  }

  Future<List<OutboxItem>> rows() =>
      (db.select(db.outboxItems)..orderBy([(t) => OrderingTerm.asc(t.id)])).get();

  void serverAnswers(
    int status, {
    Map<String, dynamic>? body,
    Duration delay = Duration.zero,
    Map<String, List<String>> headers = const {},
  }) {
    when(
      () => dio.request<dynamic>(
        any(),
        data: any(named: 'data'),
        queryParameters: any(named: 'queryParameters'),
        options: any(named: 'options'),
      ),
    ).thenAnswer((invocation) async {
      await Future<void>.delayed(delay);
      final path = invocation.positionalArguments.first as String;
      final response = Response<dynamic>(
        requestOptions: RequestOptions(path: path),
        statusCode: status,
        data: body,
        headers: Headers.fromMap(headers),
      );
      if (status >= 400) {
        throw DioException(requestOptions: response.requestOptions, response: response);
      }
      return response;
    });
  }

  List<String> sentPaths() => verify(
        () => dio.request<dynamic>(
          captureAny(),
          data: any(named: 'data'),
          queryParameters: any(named: 'queryParameters'),
          options: any(named: 'options'),
        ),
      ).captured.cast<String>();

  void expectNothingSent() => verifyNever(
        () => dio.request<dynamic>(
          any(),
          data: any(named: 'data'),
          queryParameters: any(named: 'queryParameters'),
          options: any(named: 'options'),
        ),
      );

  test('does nothing when there is nothing queued', () async {
    await newWorker().processOutbox();

    expectNothingSent();
  });

  test('a successful sync removes the item from the outbox', () async {
    await queue();
    serverAnswers(200);

    await newWorker().processOutbox();

    expect(await rows(), isEmpty);
  });

  test('replays the stored query parameters and headers', () async {
    await queue(
      queryParameters: jsonEncode({'draft': 'true', 'page': 2}),
      headers: jsonEncode({'Content-Type': 'application/x-www-form-urlencoded', 'X-Tenant': 'a1'}),
    );
    serverAnswers(200);

    await newWorker().processOutbox();

    final captured = verify(
      () => dio.request<dynamic>(
        any(),
        data: any(named: 'data'),
        queryParameters: captureAny(named: 'queryParameters'),
        options: captureAny(named: 'options'),
      ),
    ).captured;
    expect(captured[0], {'draft': 'true', 'page': 2});
    final options = captured[1] as Options;
    expect(options.headers, containsPair('X-Tenant', 'a1'));
    expect(options.headers, containsPair('Content-Type', 'application/x-www-form-urlencoded'));
  });

  test(
    'a permanent (4xx) failure is parked as rejected WITH its reason, never '
    'deleted and never retried',
    () async {
      await queue();
      serverAnswers(422, body: {
        'error': {'code': 'wall.001', 'message': 'Insufficient funds'},
      });

      await newWorker().processOutbox();

      final row = (await rows()).single;
      expect(row.status, 'rejected');
      expect(row.lastError, 'HTTP 422 wall.001 Insufficient funds');
      expect(row.lockedBy, isNull);
    },
  );

  for (final status in [401, 408, 409, 425, 429]) {
    test('HTTP $status is transient: retried later, not rejected', () async {
      await queue();
      serverAnswers(status);

      await newWorker().processOutbox();

      expect((await rows()).single.status, 'failed');
    });
  }

  test(
    'a transient (5xx) failure marks the item failed with an incremented '
    'retry count and a nextRetryAt, and releases the claim',
    () async {
      await queue(retryCount: 2);
      serverAnswers(503);

      await newWorker().processOutbox();

      final row = (await rows()).single;
      expect(row.status, 'failed');
      expect(row.retryCount, 3);
      // Drift stores whole seconds, and the jitter may be 0.
      expect(row.nextRetryAt!.isAfter(DateTime.now().subtract(const Duration(seconds: 2))), isTrue);
      expect(row.lockedBy, isNull);
      expect(row.lockedUntil, isNull);
    },
  );

  test('exceeding the max retry count moves the item to dead_letter', () async {
    await queue(retryCount: 10);
    serverAnswers(503);

    await newWorker().processOutbox();

    expect((await rows()).single.status, 'dead_letter');
  });

  group('order (M6)', () {
    test('a transient failure stops the cycle; later writes wait behind it', () async {
      await queue(path: '/first');
      await queue(path: '/second');
      serverAnswers(503);

      await newWorker().processOutbox();

      expect(sentPaths(), ['/first']);
      expect((await rows()).map((r) => r.status), ['failed', 'pending']);
    });

    test('an earlier row waiting for its retry time blocks later rows', () async {
      await queue(path: '/first', status: 'failed', nextRetryAt: DateTime.now().add(const Duration(minutes: 5)));
      await queue(path: '/second');
      serverAnswers(200);

      await newWorker().processOutbox();

      expectNothingSent();
      expect(await rows(), hasLength(2));
    });

    test('rows are sent oldest first', () async {
      await queue(path: '/a');
      await queue(path: '/b');
      await queue(path: '/c');
      serverAnswers(200);

      await newWorker().processOutbox();

      expect(sentPaths(), ['/a', '/b', '/c']);
      expect(await rows(), isEmpty);
    });

    test('a rejected row does not block the rows behind it', () async {
      await queue(path: '/first', status: 'rejected');
      await queue(path: '/second');
      serverAnswers(200);

      await newWorker().processOutbox();

      expect(sentPaths(), ['/second']);
    });
  });

  group('dependency groups', () {
    void serverAnswersByPath(Map<String, int> statusByPath) {
      when(
        () => dio.request<dynamic>(
          any(),
          data: any(named: 'data'),
          queryParameters: any(named: 'queryParameters'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((invocation) async {
        final path = invocation.positionalArguments.first as String;
        final status = statusByPath[path] ?? 200;
        final response = Response<dynamic>(
          requestOptions: RequestOptions(path: path),
          statusCode: status,
          data: status >= 400
              ? {
                  'data': null,
                  'error': {'code': 'shop.001', 'message': 'Sold out'},
                }
              : null,
        );
        if (status >= 400) {
          throw DioException(requestOptions: response.requestOptions, response: response);
        }
        return response;
      });
    }

    test('a rejected order cancels its payment, which is never sent', () async {
      await queue(path: '/orders', groupKey: 'order-1');
      await queue(path: '/orders/1/pay', groupKey: 'order-1');
      serverAnswersByPath({'/orders': 422});

      await newWorker().processOutbox();

      expect(sentPaths(), ['/orders']);
      final all = await rows();
      expect(all.map((r) => r.status), ['rejected', 'cancelled']);
      expect(all.last.lastError, contains('order-1'));
      expect(all.last.lastError, contains('shop.001'));
    });

    test('other groups and ungrouped rows behind it are still sent', () async {
      await queue(path: '/orders', groupKey: 'order-1');
      await queue(path: '/orders/1/pay', groupKey: 'order-1');
      await queue(path: '/orders-2', groupKey: 'order-2');
      await queue(path: '/profile');
      serverAnswersByPath({'/orders': 422});

      await newWorker().processOutbox();

      expect(sentPaths(), ['/orders', '/orders-2', '/profile']);
      expect((await rows()).map((r) => r.status), ['rejected', 'cancelled']);
    });

    test('a dead-lettered row cancels the rest of its group', () async {
      await queue(path: '/orders', groupKey: 'order-1', retryCount: 10);
      await queue(path: '/orders/1/pay', groupKey: 'order-1');
      serverAnswersByPath({'/orders': 503});

      await newWorker().processOutbox();

      expect((await rows()).map((r) => r.status), ['dead_letter', 'cancelled']);
    });

    test('a delivered row lets the rest of its group go', () async {
      await queue(path: '/orders', groupKey: 'order-1');
      await queue(path: '/orders/1/pay', groupKey: 'order-1');
      serverAnswersByPath({});

      await newWorker().processOutbox();

      expect(sentPaths(), ['/orders', '/orders/1/pay']);
      expect(await rows(), isEmpty);
    });

    test('a group with open rows reports it, and stops once they are gone', () async {
      await queue(path: '/orders', groupKey: 'order-1');
      expect(await db.outboxDao.hasOpenInGroup('order-1'), isTrue);
      expect(await db.outboxDao.hasOpenInGroup('order-2'), isFalse);
      serverAnswersByPath({});
      await newWorker().processOutbox();
      expect(await db.outboxDao.hasOpenInGroup('order-1'), isFalse);
    });
  });

  group('undecodable rows (M5)', () {
    test('a payload that is not JSON is rejected once, not retried forever', () async {
      await queue(payload: '{not json');
      await queue(path: '/next');
      serverAnswers(200);

      await newWorker().processOutbox();
      await newWorker().processOutbox();

      final all = await rows();
      expect(all.single.status, 'rejected');
      expect(all.single.lastError, startsWith('Invalid stored request'));
      expect(sentPaths(), ['/next']);
    });

    test('an unexpected error counts as a retry with backoff', () async {
      await queue();
      when(
        () => dio.request<dynamic>(
          any(),
          data: any(named: 'data'),
          queryParameters: any(named: 'queryParameters'),
          options: any(named: 'options'),
        ),
      ).thenThrow(StateError('adapter crashed'));

      await newWorker().processOutbox();

      final row = (await rows()).single;
      expect(row.status, 'failed');
      expect(row.retryCount, 1);
      expect(row.nextRetryAt, isNotNull);
    });
  });

  group('two workers on one database (H8)', () {
    test('a row being sent by one worker is not taken by a second worker', () async {
      await queue();
      serverAnswers(200, delay: const Duration(milliseconds: 50));

      final app = newWorker();
      final background = newWorker();
      await Future.wait([app.processOutbox(), background.processOutbox()]);

      expect(sentPaths(), hasLength(1));
      expect(await rows(), isEmpty);
    });

    test('a new worker does not reset a live claim back to pending', () async {
      await queue(
        status: 'syncing',
        lockedBy: 'other-worker',
        lockedUntil: DateTime.now().add(const Duration(minutes: 5)),
      );
      serverAnswers(200);

      await newWorker().processOutbox();

      expectNothingSent();
      final row = (await rows()).single;
      expect(row.status, 'syncing');
      expect(row.lockedBy, 'other-worker');
    });

    test('a claim whose lease ran out (killed worker) is taken over and sent', () async {
      await queue(
        status: 'syncing',
        lockedBy: 'dead-worker',
        lockedUntil: DateTime.now().subtract(const Duration(minutes: 1)),
      );
      serverAnswers(200);

      await newWorker().processOutbox();

      expect(await rows(), isEmpty);
    });

    test('a syncing row without a lease (older app version) is recovered', () async {
      await queue(status: 'syncing');
      serverAnswers(200);

      await newWorker().processOutbox();

      expect(await rows(), isEmpty);
    });

    test('a worker that lost its claim does not overwrite the new owner', () async {
      final id = await queue();
      final claimed = await db.outboxDao.claimNext(owner: 'slow', lease: const Duration(minutes: 5));
      expect(claimed!.id, id);

      // The slow worker's lease runs out and another worker takes the row.
      await (db.update(db.outboxItems)..where((t) => t.id.equals(id))).write(
        OutboxItemsCompanion(lockedUntil: Value(DateTime.now().subtract(const Duration(seconds: 5)))),
      );
      final retaken = await db.outboxDao.claimNext(owner: 'fast', lease: const Duration(minutes: 5));
      expect(retaken!.lockedBy, 'fast');

      expect(await db.outboxDao.completeClaim(id, 'slow'), isFalse);
      expect(await db.outboxDao.releaseClaim(id, 'slow', status: 'failed'), isFalse);
      final row = (await rows()).single;
      expect(row.lockedBy, 'fast');
      expect(row.status, 'syncing');
    });
  });

  test('a concurrent processOutbox call in one worker does not double-send', () async {
    await queue();
    serverAnswers(200, delay: const Duration(milliseconds: 20));
    final worker = newWorker();

    await Future.wait([worker.processOutbox(), worker.processOutbox()]);

    expect(sentPaths(), hasLength(1));
  });

  group('delivery notices (ADR-012)', () {
    const closed = OutboxNotice(
      title: 'Shift closed',
      body: 'Everything was sent.',
      deepLink: '/quay/shift/7',
    );

    test('a delivered row shows its notice once, after the rows before it', () async {
      await queue(path: '/v1/orders/1');
      await queue(path: '/v1/shifts/7/close', notice: closed.encode());
      serverAnswers(200);
      final sink = _RecordingSink();

      await newWorker(sink: sink).processOutbox();
      await newWorker(sink: sink).processOutbox();

      expect(sentPaths(), ['/v1/orders/1', '/v1/shifts/7/close']);
      expect(sink.shown.map((n) => n.deepLink), ['/quay/shift/7']);
      expect(sink.shown.single.title, 'Shift closed');
    });

    test('a refused row shows no notice', () async {
      await queue(notice: closed.encode());
      serverAnswers(422);
      final sink = _RecordingSink();

      await newWorker(sink: sink).processOutbox();

      expect(sink.shown, isEmpty);
      expect((await rows()).single.status, 'rejected');
    });

    test('a row that waits for a retry shows no notice yet', () async {
      await queue(notice: closed.encode());
      serverAnswers(503);
      final sink = _RecordingSink();

      await newWorker(sink: sink).processOutbox();

      expect(sink.shown, isEmpty);
    });

    test('a notice that cannot be shown does not undo the delivery', () async {
      await queue(notice: closed.encode());
      serverAnswers(200);
      final sink = _RecordingSink()..fail = true;

      await newWorker(sink: sink).processOutbox();

      expect(await rows(), isEmpty, reason: 'delivered and removed');
    });

    test('a malformed notice is ignored', () async {
      await queue(notice: '{"title": 3}');
      serverAnswers(200);
      final sink = _RecordingSink();

      await newWorker(sink: sink).processOutbox();

      expect(sink.shown, isEmpty);
      expect(await rows(), isEmpty);
    });

    test('notices round-trip and refuse garbage', () {
      final back = OutboxNotice.tryDecode(closed.encode())!;
      expect([back.title, back.body, back.deepLink], ['Shift closed', 'Everything was sent.', '/quay/shift/7']);
      expect(OutboxNotice.tryDecode('not json'), isNull);
      expect(OutboxNotice.tryDecode('[]'), isNull);
      expect(OutboxNotice.tryDecode(null), isNull);
    });
  });

  test('when the network comes back, a row that failed offline is sent at once, not after its backoff', () async {
    final changes = StreamController<List<ConnectivityResult>>.broadcast();
    addTearDown(changes.close);
    when(() => connectivity.onConnectivityChanged).thenAnswer((_) => changes.stream);
    await queue(
      status: 'failed',
      retryCount: 3,
      nextRetryAt: DateTime.now().add(const Duration(minutes: 8)),
    );
    serverAnswers(200);
    newWorker();

    changes.add([ConnectivityResult.wifi]);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(sentPaths(), ['/v1/profile']);
    expect(await rows(), isEmpty);
  });

  group('server-requested waits', () {
    test('a 503 with Retry-After is not retried before that time', () async {
      await queue();
      serverAnswers(503, headers: {'retry-after': ['120']});

      await newWorker().processOutbox();

      final row = (await rows()).single;
      expect(row.status, 'failed');
      expect(
        row.nextRetryAt!.isAfter(DateTime.now().add(const Duration(seconds: 115))),
        isTrue,
      );
    });

    test('a write due in a few seconds is retried then, not on the next minute tick', () async {
      when(() => connectivity.checkConnectivity()).thenAnswer((_) async => [ConnectivityResult.wifi]);
      await queue();
      serverAnswers(503, headers: {'retry-after': ['1']});
      // Jitter 0: the row is due when the server said (1 s).
      final worker = newWorker(random: _ZeroRandom());
      await worker.processOutbox();
      expect((await rows()).single.status, 'failed');

      serverAnswers(200);
      // Drift keeps whole seconds, so the row is due within 2 s.
      await Future<void>.delayed(const Duration(milliseconds: 2600));

      expect(await rows(), isEmpty);
    });
  });

  test('going offline does not reset retry times', () async {
    final changes = StreamController<List<ConnectivityResult>>.broadcast();
    addTearDown(changes.close);
    when(() => connectivity.onConnectivityChanged).thenAnswer((_) => changes.stream);
    final later = DateTime.now().add(const Duration(minutes: 8));
    await queue(status: 'failed', nextRetryAt: later);
    newWorker();

    changes.add([ConnectivityResult.none]);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect((await rows()).single.nextRetryAt, isNotNull);
    expectNothingSent();
  });
}
