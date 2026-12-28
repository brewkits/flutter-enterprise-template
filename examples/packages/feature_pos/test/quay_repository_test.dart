import 'package:core_network_api/realtime/i_realtime_channel.dart';
import 'package:dio/dio.dart';
import 'package:feature_pos/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/quay_harness.dart';

/// Quầy's sales on the real data stack against the stateful mock server.
void main() {
  late QuayHarness h;
  late Shift shift;

  setUp(() async {
    h = await QuayHarness.start();
    await h.repo.refreshMenu();
    shift = await h.repo.openShift('stall_a');
  });
  tearDown(() async => h.dispose());

  Future<MenuItem> item(String id) async =>
      (await h.repo.watchMenu().first).firstWhere((m) => m.id == id);

  Future<List<CartLine>> cart(Map<String, int> lines) async => [
    for (final e in lines.entries) CartLine(item: await item(e.key), qty: e.value),
  ];

  int merchant() => h.balance('acc_alice_vnd');

  test('online: the sale is paid at once and the money moves', () async {
    final order = await h.repo.sell(shift: shift, cart: await cart({'tra_dao': 2, 'banh_mi': 1}));

    expect(order.status, OrderStatus.paid);
    expect(order.totalMinor, 2 * 35000 + 30000);
    expect(merchant(), 100000);
    expect(h.server.shop.orders[order.id]!.paymentTxnId, isNotNull);
  });

  test('offline: sales are queued, then delivered in order, each charged once', () async {
    h.connectivity.online = false;
    final ids = <String>[];
    for (final amount in [1, 2, 3]) {
      final o = await h.repo.sell(shift: shift, cart: await cart({'nuoc_mia': amount}));
      expect(o.status, OrderStatus.queued);
      ids.add(o.id);
    }
    expect(h.server.shop.orders, isEmpty);
    expect(merchant(), 0);

    h.connectivity.online = true;
    await h.repo.syncNow();

    expect(h.server.shop.orders.keys, ids, reason: 'same order as sold');
    expect(merchant(), 6 * 20000);
    final orders = await h.repo.watchShiftOrders(shift.id).first;
    expect(orders.map((o) => o.status).toSet(), {OrderStatus.paid});
    expect(await h.baseDb.outboxDao.getItemsByStatuses(['pending', 'failed', 'rejected']), isEmpty);
  });

  test('S6 at the counter: the last item sold elsewhere while offline -> '
      'sold out, customer not charged, outbox cleaned', () async {
    h.connectivity.online = false;
    final o = await h.repo.sell(shift: shift, cart: await cart({'ly_cuoi': 1}));
    expect(o.status, OrderStatus.queued);

    h.server.shop.placeOrder(
      ownerId: 1,
      body: {
        'order_id': 'stall-b-1',
        'stall_id': 'stall_b',
        'lines': [
          {'item_id': 'ly_cuoi', 'qty': 1},
        ],
      },
      now: DateTime.now(),
    );

    h.connectivity.online = true;
    await h.repo.syncNow();

    final settled = (await h.repo.order(o.id))!;
    expect(settled.status, OrderStatus.soldOut);
    expect(settled.reason, contains('shop.001'));
    expect(h.server.stats['shop_pay_attempts'] ?? 0, 0);
    expect(merchant(), 0);
    expect(await h.baseDb.outboxDao.getItemsByStatuses(['rejected', 'cancelled']), isEmpty);
  });

  test('online, an item already sold out is refused at once and never charged', () async {
    await h.repo.sell(shift: shift, cart: await cart({'ly_cuoi': 1}));
    final second = await h.repo.sell(shift: shift, cart: await cart({'ly_cuoi': 1}));

    expect(second.status, OrderStatus.soldOut);
    expect(h.server.stats['shop_pay_attempts'], 1, reason: 'only the first sale paid');
    expect(merchant(), 99000);
  });

  test('S11: 10 sales offline, app killed, opened again -> all 10 delivered once, in order', () async {
    h.connectivity.online = false;
    final ids = <String>[];
    for (var i = 0; i < 10; i++) {
      ids.add((await h.repo.sell(shift: shift, cart: await cart({'tra_dao': 1}))).id);
    }

    h.restart(); // new worker and repository on the same databases
    h.connectivity.online = true;
    await h.repo.syncNow();

    expect(h.server.shop.orders.keys, ids);
    expect(h.server.ledger.txns, hasLength(10));
    expect(merchant(), 10 * 35000);
  });

  test(
    "S12: a shared till: Alice's queued sales never go out as Bob, and he never sees them",
    () async {
      h.connectivity.online = false;
      final alices = [
        (await h.repo.sell(shift: shift, cart: await cart({'tra_dao': 1}))).id,
        (await h.repo.sell(shift: shift, cart: await cart({'banh_mi': 1}))).id,
      ];

      // Alice hands the till to Bob with both sales still queued.
      await h.logout();
      h.connectivity.online = true;
      await h.login('bob@example.com');
      await h.repo.syncNow();

      expect(h.server.shop.orders, isEmpty, reason: "Alice's sales were not sent with Bob's token");
      expect(await h.repo.currentShift(), isNull, reason: "Bob does not see Alice's open shift");
      expect(await h.repo.shiftById(shift.id), isNull);
      expect(await h.repo.watchShiftOrders(shift.id).first, isEmpty, reason: 'not by its id either');
      expect(await h.repo.watchPendingWrites().first, 0, reason: "Bob's strip counts only his writes");
      for (final id in alices) {
        expect((await h.repo.order(id))!.status, OrderStatus.queued, reason: 'not settled for Bob');
      }

      // Bob sells on his own shift; his sale is his.
      final bobs = await h.repo.openShift('stall_b');
      final sale = await h.repo.sell(shift: bobs, cart: await cart({'tra_dao': 1}));
      expect(sale.status, OrderStatus.paid);
      expect(h.server.shop.orders.keys, [sale.id]);

      // Alice signs in again: her shift is back, and her sales go out as
      // hers, on their own (signing in starts a delivery cycle).
      await h.logout();
      await h.login('alice@example.com');
      // Each sale is two writes (order, then payment): wait for both.
      bool allPaid() => alices.every((id) => h.server.shop.orders[id]?.paymentTxnId != null);
      for (var i = 0; i < 250 && !allPaid(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      // The server has the last write a moment before the outbox here has its
      // answer.
      for (var i = 0; i < 250 && await h.repo.watchPendingWrites().first != 0; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      // What QuaySessionCubit does whenever the outbox changes.
      await h.repo.reconcile();

      expect((await h.repo.currentShift())?.id, shift.id);
      expect(h.server.shop.orders.keys, [sale.id, ...alices]);
      final bobId = h.server.shop.orders[sale.id]!.ownerId;
      for (final id in alices) {
        expect(h.server.shop.orders[id]!.ownerId, isNot(bobId), reason: 'delivered as Alice');
        expect((await h.repo.order(id))!.status, OrderStatus.paid);
      }
    },
  );

  test('S8 at the counter: payment response lost after commit -> paid once', () async {
    final c = await cart({'ca_phe_muoi': 1});
    // The order goes through; the payment's response is lost after commit.
    var armed = false;
    h.dio.interceptors.insert(
      0,
      InterceptorsWrapper(
        onRequest: (o, handler) {
          if (o.path.endsWith('/pay') && !armed) {
            armed = true;
            h.server.chaos.dropAfterCommitNext = 1;
          }
          handler.next(o);
        },
      ),
    );
    final o = await h.repo.sell(shift: shift, cart: c);
    expect(o.status, isNot(OrderStatus.failed), reason: 'a lost response is queued, not failed');

    await h.repo.syncNow();
    expect((await h.repo.order(o.id))!.status, OrderStatus.paid);
    expect(merchant(), 39000);
    expect(h.server.ledger.txns, hasLength(1));
  });

  test('the menu stays usable offline', () async {
    h.connectivity.online = false;
    await expectLater(h.repo.refreshMenu(), throwsA(anything));
    expect(await h.repo.watchMenu().first, hasLength(5));
  });

  test('shifts: opening another stall closes the open shift', () async {
    final b = await h.repo.openShift('stall_b');
    expect(b.id, isNot(shift.id));
    expect((await h.repo.currentShift())!.stallId, 'stall_b');
  });

  test('live stock: a sale at another stall lowers the stock here at once', () async {
    final live = h.repo.followStock();
    addTearDown(live.close);
    await live.status.firstWhere((s) => s == RealtimeStatus.open);

    // Stall B's tablet sells 3 peach teas; this counter did nothing.
    await h.dio.post<dynamic>(
      '/v1/shop/orders',
      data: {
        'order_id': 'from-stall-b',
        'stall_id': 'stall_b',
        'lines': [
          {'item_id': 'tra_dao', 'qty': 3},
        ],
      },
      options: Options(headers: {'X-Idempotency-Key': 'order-from-stall-b'}),
    );

    final updated = await h.repo
        .watchMenu()
        .map((m) => m.firstWhere((i) => i.id == 'tra_dao').stock)
        .firstWhere((stock) => stock == 37)
        .timeout(const Duration(seconds: 5));
    expect(updated, 37);
  });

  test('live stock: an older stock event never overwrites a newer menu', () async {
    final tra = await item('tra_dao');
    await h.repo.applyStock('tra_dao', stock: 1, version: tra.version - 1);
    expect((await item('tra_dao')).stock, tra.stock);
    await h.repo.applyStock('tra_dao', stock: 5, version: tra.version + 1);
    expect((await item('tra_dao')).stock, 5);
  });
}
