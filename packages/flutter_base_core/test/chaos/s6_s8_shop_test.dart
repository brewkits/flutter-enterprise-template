import 'dart:async';
import 'dart:convert';

import 'package:core_network_api/realtime/i_realtime_channel.dart';
import 'package:core_network_api/realtime/sse_channel.dart';
import 'package:dio/dio.dart';
import 'package:flutter_base_core/network/interceptor/offline_write_interceptor.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

/// The pop-up shop scenarios on the real client stack: an order and
/// its payment travel through the outbox as one dependency group, and the
/// kitchen follows orders over Server-Sent Events through the same Dio (auth,
/// HMAC, interceptors) as every other request.
void main() {
  late ChaosHarness h;

  setUp(() async {
    h = await ChaosHarness.start();
    await h.login();
  });
  tearDown(() async => h.dispose());

  Future<void> drain() => h.worker.processOutbox();

  Options write(String group, String key) => Options(
    extra: <String, dynamic>{
      'offline_write': true,
      OfflineWriteInterceptor.groupExtra: group,
      'idempotency_key': key,
    },
  );

  /// Sells [itemId] at the counter: the order, then the payment, exactly as
  /// a shop's repository issues them.
  Future<List<int?>> sell(String orderId, String itemId, {int qty = 1}) async {
    final order = await h.dio.post<dynamic>(
      '/v1/shop/orders',
      data: <String, dynamic>{
        'order_id': orderId,
        'stall_id': 'stall_a',
        'lines': [
          {'item_id': itemId, 'qty': qty},
        ],
      },
      options: write('order-$orderId', 'order-$orderId'),
    );
    final pay = await h.dio.post<dynamic>(
      '/v1/shop/orders/$orderId/pay',
      data: <String, dynamic>{
        'payer_account_id': 'acc_bob_vnd',
        'pay_token': 'demo-pay-bob',
      },
      options: write('order-$orderId', 'pay-$orderId'),
    );
    return [order.statusCode, pay.statusCode];
  }

  int merchant() => h.balance('acc_alice_vnd');

  test('S6: the last item is sold by another stall while this one is offline '
      '-> order refused, its payment never sent, no money moves', () async {
    h.connectivity.setOnline(online: false);
    expect(await sell('a-1', 'ly_cuoi'), [202, 202]);

    // Meanwhile stall B, online, takes the last one.
    h.server.shop.placeOrder(
      ownerId: 1,
      body: <String, dynamic>{
        'order_id': 'b-1',
        'stall_id': 'stall_b',
        'lines': [
          {'item_id': 'ly_cuoi', 'qty': 1},
        ],
      },
      now: DateTime.now(),
    );

    h.connectivity.setOnline(online: true);
    await drain();

    final rows = await h.outbox();
    expect(rows.map((r) => r.status), ['rejected', 'cancelled']);
    expect(rows.first.lastError, contains('shop.001'));
    expect(h.server.stats['shop_pay_attempts'] ?? 0, 0, reason: 'payment must not even be tried');
    expect(merchant(), 0);
    final attention = await h.monitor.getAttention();
    expect(attention.map((i) => i.groupKey).toSet(), {'order-a-1'});
  });

  test('a payment made online right after a queued order waits behind it', () async {
    h.connectivity.setOnline(online: false);
    await h.dio.post<dynamic>(
      '/v1/shop/orders',
      data: <String, dynamic>{
        'order_id': 'o1',
        'stall_id': 'stall_a',
        'lines': [
          {'item_id': 'tra_dao', 'qty': 2},
        ],
      },
      options: write('order-o1', 'order-o1'),
    );
    h.connectivity.setOnline(online: true);

    // Sent online at once, this payment would reach the server before its
    // order and be refused as "not payable".
    final pay = await h.dio.post<dynamic>(
      '/v1/shop/orders/o1/pay',
      data: <String, dynamic>{'payer_account_id': 'acc_bob_vnd', 'pay_token': 'demo-pay-bob'},
      options: write('order-o1', 'pay-o1'),
    );
    expect(pay.statusCode, 202);
    expect(pay.statusMessage, 'Queued Behind Group');

    await drain();
    expect(await h.outbox(), isEmpty);
    expect(merchant(), 70000);
  });

  test('S8: payment response lost after commit -> charged exactly once', () async {
    h.server.chaos.dropAfterCommitNext = 0;
    await h.dio.post<dynamic>(
      '/v1/shop/orders',
      data: <String, dynamic>{
        'order_id': 'o1',
        'stall_id': 'stall_a',
        'lines': [
          {'item_id': 'ca_phe_muoi', 'qty': 1},
        ],
      },
      options: write('order-o1', 'order-o1'),
    );
    h.server.chaos.dropAfterCommitNext = 1;
    try {
      await h.dio.post<dynamic>(
        '/v1/shop/orders/o1/pay',
        data: <String, dynamic>{'payer_account_id': 'acc_bob_vnd', 'pay_token': 'demo-pay-bob'},
        options: write('order-o1', 'pay-o1'),
      );
    } on DioException {
      // The client may or may not see an error; the outbox decides.
    }
    await drain();

    expect(merchant(), 39000);
    expect(h.server.shop.orders['o1']!.paymentTxnId, isNotNull);
    expect(await h.outbox(), isEmpty);
  });

  test('S7: the kitchen stream survives a drop through the real interceptor '
      'chain and loses or repeats nothing', () async {
    final channel = SseChannel(
      dio: h.dio,
      path: '/v1/shop/orders/stream',
      minBackoff: const Duration(milliseconds: 20),
      maxBackoff: const Duration(milliseconds: 50),
    );
    addTearDown(channel.dispose);
    final created = <String>[];
    final ids = <int>[];
    final sub = channel.events.listen((e) {
      if (e.type == 'order.created') {
        created.add((jsonDecode(e.data) as Map<String, dynamic>)['id'] as String);
        ids.add(int.parse(e.id!));
      }
    });
    addTearDown(sub.cancel);
    final open = channel.status.firstWhere((s) => s == RealtimeStatus.open);
    channel.connect();
    await open.timeout(const Duration(seconds: 5));

    Future<void> order(String id) => h.dio.post<dynamic>(
      '/v1/shop/orders',
      data: <String, dynamic>{
        'order_id': id,
        'stall_id': 'stall_a',
        'lines': [
          {'item_id': 'nuoc_mia', 'qty': 1},
        ],
      },
      options: Options(extra: <String, dynamic>{'idempotency_key': 'k-$id'}),
    );

    await order('o1');
    await _until(() => created.length == 1);

    // Cut every stream, then sell while the kitchen is disconnected.
    final reconnecting = channel.status.firstWhere(
      (s) => s == RealtimeStatus.reconnecting,
    );
    await h.server.dropStreams();
    await reconnecting.timeout(const Duration(seconds: 5));
    for (final id in ['o2', 'o3', 'o4']) {
      await order(id);
    }

    await _until(() => created.length == 4);
    expect(created, ['o1', 'o2', 'o3', 'o4']);
    expect(ids, orderedEquals([...ids]..sort()));
    expect(channel.connections, greaterThanOrEqualTo(2));
    expect(h.server.stats['hmac_failures'] ?? 0, 0, reason: 'the stream is signed like any request');
  });
}

Future<void> _until(bool Function() done, {Duration timeout = const Duration(seconds: 5)}) async {
  final end = DateTime.now().add(timeout);
  while (!done()) {
    if (DateTime.now().isAfter(end)) throw TimeoutException('condition not met');
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}
