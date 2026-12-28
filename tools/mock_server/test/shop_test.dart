import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_base_mock_server/mock_server.dart';
import 'package:test/test.dart';

import 'helpers.dart';

/// The pop-up shop ("Quầy") routes: stock decided by the server, orders and
/// payments exactly once, the order event stream (SSE) and the fake OTA CDN.
void main() {
  late MockServer server;
  late TestClient c;

  setUp(() async {
    server = await MockServer.start();
    c = TestClient(server);
    await c.login('alice@example.com');
  });

  tearDown(() async {
    await c.close();
    await server.close();
  });

  Future<Res> order(
    String id,
    Map<String, int> lines, {
    String? key,
    String stall = 'stall_a',
  }) => c.send(
    'POST',
    '/v1/shop/orders',
    headers: {'X-Idempotency-Key': key ?? 'order-$id'},
    body: {
      'order_id': id,
      'stall_id': stall,
      'lines': [
        for (final e in lines.entries) {'item_id': e.key, 'qty': e.value},
      ],
    },
  );

  Future<Res> pay(String id, {String? key, String token = 'demo-pay-bob'}) =>
      c.send(
        'POST',
        '/v1/shop/orders/$id/pay',
        headers: {'X-Idempotency-Key': key ?? 'pay-$id'},
        body: {'payer_account_id': 'acc_bob_vnd', 'pay_token': token},
      );

  int stockOf(Res catalog, String itemId) =>
      ((catalog.data['items'] as List).cast<Map<String, dynamic>>())
              .firstWhere((i) => i['id'] == itemId)['stock']
          as int;

  group('catalog and orders', () {
    test('catalog lists items with stock, version and VND prices', () async {
      final r = await c.send('GET', '/v1/shop/catalog');
      expect(r.status, 200);
      expect(r.data['currency'], 'VND');
      expect(r.data['merchant_account_id'], Shop.merchantAccountId);
      expect(stockOf(r, 'ly_cuoi'), 1);
    });

    test('an order takes stock, bumps the version and totals the lines', () async {
      final r = await order('o1', {'tra_dao': 2, 'banh_mi': 1});
      expect(r.status, 201);
      expect(r.data['status'], 'accepted');
      expect(r.data['total_minor'], 2 * 35000 + 30000);
      final cat = await c.send('GET', '/v1/shop/catalog');
      expect(stockOf(cat, 'tra_dao'), 38);
    });

    test('a replayed order key returns the same order and takes stock once', () async {
      final a = await order('o1', {'nuoc_mia': 3});
      final b = await order('o1', {'nuoc_mia': 3});
      expect(b.status, 201);
      expect(b.headers['idempotent-replayed'], 'true');
      expect(b.data, a.data);
      expect(stockOf(await c.send('GET', '/v1/shop/catalog'), 'nuoc_mia'), 47);
    });

    test('S6: two stalls sell the last item offline; the second is refused with 422', () async {
      final first = await order('stall-a-1', {'ly_cuoi': 1}, stall: 'stall_a');
      final second = await order('stall-b-1', {'ly_cuoi': 1}, stall: 'stall_b');
      expect(first.status, 201);
      expect(second.status, 422, reason: '409 would make the outbox retry forever');
      expect(second.errorCode, ShopCodes.soldOut);
      expect(stockOf(await c.send('GET', '/v1/shop/catalog'), 'ly_cuoi'), 0);
    });

    test('a refused order changes no stock at all', () async {
      final r = await order('o1', {'tra_dao': 1, 'ly_cuoi': 2});
      expect(r.errorCode, ShopCodes.soldOut);
      expect(stockOf(await c.send('GET', '/v1/shop/catalog'), 'tra_dao'), 40);
    });

    test('the same order id with another key is a duplicate, not a second order', () async {
      await order('o1', {'tra_dao': 1});
      final r = await order('o1', {'tra_dao': 1}, key: 'other-key');
      expect(r.status, 422);
      expect(r.errorCode, ShopCodes.duplicateOrder);
    });

    test('kitchen moves an order forward only, and repeating a status is harmless', () async {
      await order('o1', {'tra_dao': 1});
      Future<Res> set(String s) => c.send(
        'POST',
        '/v1/shop/orders/o1/status',
        body: {'status': s},
      );
      expect((await set('preparing')).data['status'], 'preparing');
      expect((await set('preparing')).status, 200);
      expect((await set('collected')).errorCode, ShopCodes.badTransition);
    });

    test('the order list is oldest first and can leave out collected orders', () async {
      await order('o1', {'tra_dao': 1});
      await order('o2', {'nuoc_mia': 1});
      for (final s in ['preparing', 'ready', 'collected']) {
        await c.send('POST', '/v1/shop/orders/o1/status', body: {'status': s});
      }
      final all = await c.send('GET', '/v1/shop/orders');
      expect(all.status, 200);
      expect(
        (all.data['orders'] as List).map((o) => (o as Map)['id']),
        ['o1', 'o2'],
      );
      expect(all.data['last_event_id'], server.shop.lastEventId);
      final open = await c.send('GET', '/v1/shop/orders', query: {'open': true});
      expect((open.data['orders'] as List).map((o) => (o as Map)['id']), ['o2']);
    });

    test("the order list holds only the caller's orders", () async {
      await order('o1', {'tra_dao': 1});
      final bob = TestClient(server, deviceId: 'device-bob');
      addTearDown(bob.close);
      await bob.login('bob@example.com');
      final r = await bob.send('GET', '/v1/shop/orders');
      expect(r.data['orders'], isEmpty);
    });

    test('a stream opened from the list id brings only newer events', () async {
      await order('o1', {'tra_dao': 1});
      final list = await c.send('GET', '/v1/shop/orders');
      final s = await _SseClient.open(
        server,
        c,
        lastEventId: list.data['last_event_id'] as int,
      );
      addTearDown(s.close);
      await order('o2', {'nuoc_mia': 1});
      final e = await s.next();
      expect(e.type, 'order.created');
      expect(e.data['id'], 'o2');
    });

    test("another user cannot see alice's order", () async {
      await order('o1', {'tra_dao': 1});
      final bob = TestClient(server, deviceId: 'device-bob');
      addTearDown(bob.close);
      await bob.login('bob@example.com');
      expect((await bob.send('GET', '/v1/shop/orders/o1')).status, 404);
    });
  });

  group('payment', () {
    test("pay moves the total from bob's wallet to the stall, once", () async {
      await order('o1', {'ca_phe_muoi': 2});
      final before = await c.state();
      final r = await pay('o1');
      expect(r.status, 201);
      expect(r.data['paid'], isTrue);
      final after = await c.state();
      expect(balanceOf(after, 'acc_bob_vnd'), balanceOf(before, 'acc_bob_vnd') - 78000);
      expect(balanceOf(after, 'acc_alice_vnd'), 78000);
      expect(after['totals_by_currency'], before['totals_by_currency']);
    });

    test('S8: response lost after commit, retried with the same key, charged once', () async {
      await order('o1', {'tra_dao': 1});
      await c.chaos({'drop_after_commit_next': 1});
      await expectLater(pay('o1'), throwsA(isA<HttpException>()));
      final retry = await pay('o1');
      expect(retry.status, 201);
      expect(retry.headers['idempotent-replayed'], 'true');
      expect(balanceOf(await c.state(), 'acc_alice_vnd'), 35000);
    });

    test('the money in the ledger stays what it was at seeding (/__state)', () async {
      await order('o1', {'tra_dao': 2});
      await pay('o1');
      final r = await c.send('GET', '/__state', authorized: false, signed: false);
      expect(r.data['totals_by_currency'], r.data['initial_totals_by_currency']);
      expect((r.data['initial_totals_by_currency'] as Map)['VND'], isPositive);
    });

    test('a paid order is never charged again, even with a new key', () async {
      await order('o1', {'tra_dao': 1});
      await pay('o1');
      final again = await pay('o1', key: 'a-brand-new-key');
      expect(again.status, 422);
      expect(again.errorCode, ShopCodes.alreadyPaid);
      expect(balanceOf(await c.state(), 'acc_alice_vnd'), 35000);
    });

    test('paying an order that was refused for stock is refused too', () async {
      await order('a', {'ly_cuoi': 1});
      await order('b', {'ly_cuoi': 1});
      final r = await pay('b');
      expect(r.status, 422);
      expect(r.errorCode, ShopCodes.notPayable);
    });

    test('a wrong payment token is refused and moves nothing', () async {
      await order('o1', {'tra_dao': 1});
      final r = await pay('o1', token: 'stolen');
      expect(r.errorCode, ShopCodes.badPayToken);
      expect(balanceOf(await c.state(), 'acc_alice_vnd'), 0);
    });
  });

  group('shift close', () {
    Future<Res> close(String shift, List<String> ids, {String? key}) => c.send(
      'POST',
      '/v1/shop/shifts/$shift/close',
      headers: {'X-Idempotency-Key': key ?? 'close-$shift'},
      body: {'stall_id': 'stall_a', 'order_ids': ids},
    );

    test('counts accepted, paid, money taken and what never arrived', () async {
      await order('o1', {'tra_dao': 2});
      await pay('o1');
      await order('o2', {'banh_mi': 1});
      await order('o3', {'ly_cuoi': 1});
      await order('o4', {'ly_cuoi': 1}); // sold out: refused

      final r = await close('s1', ['o1', 'o2', 'o3', 'o4', 'never-sent']);
      expect(r.status, 200);
      expect(r.data['orders_accepted'], 3);
      expect(r.data['orders_paid'], 1);
      expect(r.data['paid_total_minor'], 70000);
      expect(r.data['missing_order_ids'], ['o4', 'never-sent']);
    });

    test('GET /__shop lists closed shifts, for a deep link to a report', () async {
      await close('s1', const []);
      final shop = await c.send('GET', '/__shop', signed: false, authorized: false);
      expect(shop.data['closed_shifts'], ['s1']);
    });

    test('closing again, even with a new key, answers the first report', () async {
      await order('o1', {'tra_dao': 1});
      final first = await close('s1', ['o1']);
      await pay('o1');
      final again = await close('s1', ['o1'], key: 'close-s1-again');
      expect(again.data, first.data);
      expect(again.data['orders_paid'], 0, reason: 'the report is what the server saw at close');
    });

    test('the report can be read back once closed, and only by its owner', () async {
      expect((await c.send('GET', '/v1/shop/shifts/s1')).status, 404);
      await order('o1', {'tra_dao': 1});
      await close('s1', ['o1']);
      final r = await c.send('GET', '/v1/shop/shifts/s1');
      expect(r.status, 200);
      expect(r.data['orders_accepted'], 1);
      expect(r.data.containsKey('owner_id'), isFalse);
      final bob = TestClient(server, deviceId: 'device-bob');
      addTearDown(bob.close);
      await bob.login('bob@example.com');
      expect((await bob.send('GET', '/v1/shop/shifts/s1')).status, 404);
    });

    test("another user's orders are not counted", () async {
      await order('o1', {'tra_dao': 1});
      final bob = TestClient(server, deviceId: 'device-bob');
      addTearDown(bob.close);
      await bob.login('bob@example.com');
      final r = await bob.send(
        'POST',
        '/v1/shop/shifts/s9/close',
        headers: {'X-Idempotency-Key': 'close-s9'},
        body: {'stall_id': 'stall_a', 'order_ids': ['o1']},
      );
      expect(r.data['orders_accepted'], 0);
      expect(r.data['missing_order_ids'], ['o1']);
    });
  });

  group('order event stream (SSE)', () {
    test('a new order reaches an open stream', () async {
      final s = await _SseClient.open(server, c);
      addTearDown(s.close);
      await order('o1', {'tra_dao': 1});
      final e = await s.next();
      expect(e.type, 'order.created');
      expect((e.data['id']), 'o1');
    });

    test('S7: stream dropped, reconnect with Last-Event-ID loses nothing and repeats nothing', () async {
      final s = await _SseClient.open(server, c);
      await order('o1', {'tra_dao': 1});
      final seen = await s.next();
      await c.chaos({'drop_streams': true});
      await s.done;

      for (var i = 2; i <= 6; i++) {
        await order('o$i', {'nuoc_mia': 1});
      }
      final again = await _SseClient.open(server, c, lastEventId: seen.id);
      addTearDown(again.close);
      final created = <String>[];
      final ids = <int>[];
      while (created.length < 5) {
        final e = await again.next();
        ids.add(e.id);
        if (e.type == 'order.created') created.add(e.data['id'] as String);
      }
      expect(created, ['o2', 'o3', 'o4', 'o5', 'o6']);
      expect(ids, orderedEquals([...ids]..sort()));
      expect(ids.first, greaterThan(seen.id));
    });

    test('a Last-Event-ID older than the buffer gets a reset event', () async {
      for (var i = 1; i <= 3; i++) {
        await order('o$i', {'tra_dao': 1});
      }
      // Pretend the oldest events fell out of the buffer.
      server.shop.events.removeRange(0, server.shop.events.length - 1);
      final s = await _SseClient.open(server, c, lastEventId: 1);
      addTearDown(s.close);
      expect((await s.next()).type, 'reset');
    });
  });

  // A stand-in for a third party's API (examples' partner demo): plain JSON,
  // no envelope, no auth, no signing - what an app gets from someone else.
  group('fake partner host', () {
    test('serves a todo without auth or envelope; unknown ids are 404', () async {
      final http = HttpClient();
      addTearDown(() => http.close(force: true));
      Future<(int, String)> get(String path) async {
        final res = await (await http.getUrl(server.baseUri.replace(path: path))).close();
        return (res.statusCode, await utf8.decoder.bind(res).join());
      }

      final (status, body) = await get('/partner/todos/1');
      expect(status, 200);
      final todo = jsonDecode(body) as Map<String, dynamic>;
      expect(todo['id'], 1);
      expect(todo['title'], isA<String>());
      expect(todo.containsKey('data'), isFalse);
      expect((await get('/partner/todos/999')).$1, 404);
    });
  });

  group('fake CDN for OTA modules', () {
    Future<(int, String)> get(String path) async {
      final http = HttpClient();
      try {
        final req = await http.getUrl(server.baseUri.replace(path: path));
        final res = await req.close();
        return (res.statusCode, await utf8.decoder.bind(res).join());
      } finally {
        http.close(force: true);
      }
    }

    test('the manifest checksum matches the module body', () async {
      final (status, text) = await get('/cdn/modules/manifest.json');
      expect(status, 200);
      final entry = (jsonDecode(text) as List).first as Map<String, dynamic>;
      final (_, body) = await get(Uri.parse(entry['sdui_url'] as String).path);
      expect(entry['checksum'], 'sha256:${sha256.convert(utf8.encode(body))}');
    });

    test('S9: a corrupted body no longer matches the manifest checksum', () async {
      await c.chaos({'corrupt_module_next': 1});
      final (_, manifest) = await get('/cdn/modules/manifest.json');
      final entry = (jsonDecode(manifest) as List).first as Map<String, dynamic>;
      final (_, body) = await get('/cdn/modules/quay_menu_banner.json');
      expect(entry['checksum'], isNot('sha256:${sha256.convert(utf8.encode(body))}'));
    });

    test('publishing a module bumps its version and checksum', () async {
      final r = await c.send(
        'POST',
        '/__modules',
        body: {
          'name': 'quay_menu_banner',
          'layout': {'type': 'text', 'props': {'text': 'Hết bánh mì'}},
        },
        signed: false,
        authorized: false,
      );
      expect(r.data['version'], 2);
      final (_, body) = await get('/cdn/modules/quay_menu_banner.json');
      expect(body, contains('Hết bánh mì'));
    });
  });
}

class _SseEvent {
  _SseEvent(this.id, this.type, this.data);

  final int id;
  final String type;
  final Map<String, dynamic> data;
}

/// Minimal SSE reader for the tests, signed like every /v1 request.
class _SseClient {
  _SseClient._(this._http, this._events, this.done);

  final HttpClient _http;
  final StreamQueue _events;
  final Future<void> done;

  static Future<_SseClient> open(
    MockServer server,
    TestClient c, {
    int? lastEventId,
  }) async {
    final http = HttpClient();
    const path = '/v1/shop/orders/stream';
    final req = await http.getUrl(server.baseUri.replace(path: path));
    final ts = DateTime.now().millisecondsSinceEpoch.toString();
    req.headers
      ..set('X-Api-Key', server.config.apiKey)
      ..set('Authorization', 'Bearer ${c.accessToken}')
      ..set('X-Timestamp', ts)
      ..set('X-Device-ID', c.deviceId)
      ..set(
        'X-Signature',
        sign(
          apiKey: server.config.apiKey,
          deviceId: c.deviceId,
          path: path,
          timestamp: ts,
        ),
      );
    if (lastEventId != null) req.headers.set('Last-Event-ID', '$lastEventId');
    final res = await req.close();
    expect(res.statusCode, 200);
    expect(res.headers.contentType?.mimeType, 'text/event-stream');

    final controller = StreamController<_SseEvent>();
    final done = Completer<void>();
    var id = 0;
    var type = 'message';
    var data = StringBuffer();
    res
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
          (line) {
            if (line.isEmpty) {
              if (data.isNotEmpty) {
                controller.add(
                  _SseEvent(
                    id,
                    type,
                    jsonDecode(data.toString()) as Map<String, dynamic>,
                  ),
                );
              }
              type = 'message';
              data = StringBuffer();
            } else if (line.startsWith('id: ')) {
              id = int.parse(line.substring(4));
            } else if (line.startsWith('event: ')) {
              type = line.substring(7);
            } else if (line.startsWith('data: ')) {
              data.write(line.substring(6));
            }
          },
          // Closing the client in tearDown cuts the stream: not a failure.
          onError: (Object _) {},
          onDone: () {
            done.complete();
            controller.close();
          },
        );
    return _SseClient._(http, StreamQueue(controller.stream), done.future);
  }

  Future<_SseEvent> next() =>
      _events.next.timeout(const Duration(seconds: 5));

  Future<void> close() async => _http.close(force: true);
}

/// Pull-based reader over a stream (a tiny stand-in for package:async).
class StreamQueue {
  StreamQueue(Stream<_SseEvent> stream) {
    stream.listen(
      (e) => _pending.isNotEmpty ? _pending.removeAt(0).complete(e) : _buffer.add(e),
      onDone: () {
        for (final p in _pending) {
          p.completeError(StateError('stream closed'));
        }
      },
    );
  }

  final List<_SseEvent> _buffer = <_SseEvent>[];
  final List<Completer<_SseEvent>> _pending = <Completer<_SseEvent>>[];

  Future<_SseEvent> get next {
    if (_buffer.isNotEmpty) return Future.value(_buffer.removeAt(0));
    final c = Completer<_SseEvent>();
    _pending.add(c);
    return c.future;
  }
}
