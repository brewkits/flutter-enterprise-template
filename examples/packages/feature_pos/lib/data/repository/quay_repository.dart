import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:core_network_api/realtime/i_realtime_channel.dart';
import 'package:drift/drift.dart';
import 'package:feature_pos/data/local/quay_database.dart';
import 'package:feature_pos/data/remote/shop_remote_data_source.dart';
import 'package:feature_pos/domain/models.dart';
import 'package:flutter_base_core/network/outbox_account.dart';
import 'package:flutter_base_core/network/outbox_notice.dart';
import 'package:flutter_base_core/network/outbox_sync_worker.dart';
import 'package:flutter_base_core/storage/database/app_database.dart';
import 'package:flutter_base_core/storage/database/daos/outbox_dao.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:injectable/injectable.dart';
import 'package:uuid/uuid.dart';

/// Starts an outbox delivery cycle now (instead of waiting for the next
/// connectivity event or the periodic timer).
///
/// Offline it does nothing: an attempt would only fail and push the rows'
/// next retry further out, so they would wait even after the network is
/// back. The worker starts on its own when connectivity returns.
@lazySingleton
class OutboxSyncTrigger {
  OutboxSyncTrigger(this._worker, this._connectivity);

  final OutboxSyncWorker _worker;
  final Connectivity _connectivity;

  Future<void> call() async {
    final now = await _connectivity.checkConnectivity();
    if (now.every((c) => c == ConnectivityResult.none)) return;
    await _worker.processOutbox();
  }
}

/// A running [QuayRepository.followStock]. [status] feeds the counter's
/// network strip.
class LiveStock {
  LiveStock._(this._channel, this._sub);

  final IRealtimeChannel _channel;
  final StreamSubscription<RealtimeEvent> _sub;

  Stream<RealtimeStatus> get status => _channel.status;

  Future<void> pause() => _channel.close();

  void resume() => _channel.connect();

  Future<void> close() async {
    await _sub.cancel();
    await _channel.dispose();
  }
}

/// The counter's data: menu, shifts and orders on the device, and the two
/// writes of a sale (order, then payment) through the base outbox.
///
/// A sale never waits for the network. It is saved locally first, then sent;
/// offline it stays `queued` and the outbox delivers it later, in order,
/// exactly once. [reconcile] turns what the outbox did into the order's
/// status: delivered rows are deleted from the outbox, so a group with no
/// rows left was delivered completely.
@lazySingleton
class QuayRepository {
  QuayRepository(this._db, this._remote, this._outbox, this._syncNow, {OutboxAccount? account})
    : _account = account;

  final QuayDatabase _db;
  final ShopRemoteDataSource _remote;
  final OutboxDao _outbox;
  final OutboxSyncTrigger _syncNow;
  final _uuid = const Uuid();

  /// The signed-in account. When given, shifts and sales are kept per
  /// account, as the base outbox keeps their writes: on a till two cashiers
  /// share, neither sees, closes or settles the other's. Without it (tests
  /// of one cashier) nothing is filtered.
  final OutboxAccount? _account;

  /// Stands for "nobody is signed in": matches no row.
  static const _nobody = '\u0000nobody';

  /// The account to filter by: null when not scoping, [_nobody] while
  /// nobody is signed in.
  Future<String?> _scope() async {
    final account = _account;
    if (account == null) return null;
    return await account.active() ?? _nobody;
  }

  /// Who is selling now, or null while nobody is signed in or when not
  /// scoping. [QuaySessionCubit] reloads when it changes.
  Future<String?> activeAccount() async => _account?.active();

  Expression<bool> _shiftOf($ShiftsTable t, String? scope) =>
      scope == null ? const Constant(true) : t.accountId.equals(scope);

  Expression<bool> _orderOf($OrdersTable t, String? scope) =>
      scope == null ? const Constant(true) : t.accountId.equals(scope);

  /// Gives shifts and sales from before accounts were recorded to the
  /// signed-in account, as the base outbox does with its own rows.
  Future<void> adoptUnowned() async {
    final scope = await _scope();
    if (scope == null || scope == _nobody) return;
    await _db.transaction(() async {
      await (_db.update(_db.shifts)..where((t) => t.accountId.isNull()))
          .write(ShiftsCompanion(accountId: Value(scope)));
      await (_db.update(_db.orders)..where((t) => t.accountId.isNull()))
          .write(OrdersCompanion(accountId: Value(scope)));
    });
  }

  /// Sales between their local insert and the return of their writes. Their
  /// outbox rows may not exist yet, so [reconcile] must not read "no rows"
  /// as "delivered".
  final _selling = <String>{};

  static const _allOutboxStatuses = [
    'pending',
    'failed',
    'syncing',
    'rejected',
    'dead_letter',
    'cancelled',
  ];

  // ── menu ──────────────────────────────────────────────────────────────────

  Stream<List<MenuItem>> watchMenu() {
    final q = _db.select(_db.menuItems)..orderBy([(t) => OrderingTerm.asc(t.position)]);
    return q.watch().map((rows) => rows.map(_toItem).toList());
  }

  /// Reads the menu from the server into the local copy. Offline, the copy
  /// stays as it is and this throws; the counter keeps selling from it.
  Future<void> refreshMenu() async {
    final items = await _remote.fetchCatalog();
    await _db.transaction(() async {
      await _db.delete(_db.menuItems).go();
      for (var i = 0; i < items.length; i++) {
        final m = items[i];
        await _db.into(_db.menuItems).insert(
          MenuItemsCompanion.insert(
            id: m.id,
            name: m.name,
            priceMinor: m.priceMinor,
            stock: m.stock,
            version: m.version,
            position: i,
          ),
        );
      }
    });
  }

  /// Keeps the saved menu's stock current from the order event stream: a
  /// sale at any stall lowers the number here at once. When the stream says
  /// it missed events (`reset`), the menu is read again. Stock stays a hint;
  /// the server still decides each sale.
  LiveStock followStock() {
    final channel = _remote.openStream();
    // Cancelled by LiveStock.close.
    // ignore: cancel_subscriptions
    final sub = channel.events.listen((e) async {
      if (e.isReset) {
        try {
          await refreshMenu();
        } on Object catch (err) {
          Log.w('Quầy: menu reload after reset failed: $err');
        }
        return;
      }
      if (e.type != 'stock.changed') return;
      try {
        final item = jsonDecode(e.data) as Map<String, dynamic>;
        await applyStock(
          item['id'] as String,
          stock: item['stock'] as int,
          version: item['version'] as int,
        );
      } on Object catch (err) {
        Log.w('Quầy: bad stock.changed event: $err');
      }
    });
    channel.connect();
    return LiveStock._(channel, sub);
  }

  /// Sets one item's stock, unless the saved copy is already newer.
  Future<void> applyStock(String itemId, {required int stock, required int version}) =>
      (_db.update(_db.menuItems)
            ..where((t) => t.id.equals(itemId) & t.version.isSmallerThanValue(version)))
          .write(MenuItemsCompanion(stock: Value(stock), version: Value(version)));

  MenuItem _toItem(MenuItemRow r) => MenuItem(
    id: r.id,
    name: r.name,
    priceMinor: r.priceMinor,
    stock: r.stock,
    version: r.version,
  );

  // ── shifts ────────────────────────────────────────────────────────────────

  Future<Shift?> currentShift() async {
    final scope = await _scope();
    final row = await (_db.select(_db.shifts)
          ..where((t) => t.closedAt.isNull() & _shiftOf(t, scope))
          ..orderBy([(t) => OrderingTerm.desc(t.openedAt)])
          ..limit(1))
        .getSingleOrNull();
    return row == null ? null : _toShift(row);
  }

  Future<Shift> openShift(String stallId, {DateTime? now}) async {
    final open = await currentShift();
    if (open != null && open.stallId == stallId) return open;
    if (open != null) await closeShift(open.id, now: now);
    final shift = Shift(id: _uuid.v4(), stallId: stallId, openedAt: now ?? DateTime.now());
    final scope = await _scope();
    if (scope == _nobody) throw StateError('Quầy: nobody is signed in');
    await _db.into(_db.shifts).insert(
      ShiftsCompanion.insert(
        id: shift.id,
        stallId: stallId,
        openedAt: shift.openedAt,
        accountId: Value(scope),
      ),
    );
    return shift;
  }

  /// Closes the shift here and on the server. The server's close goes
  /// through the outbox behind every order and payment of the shift, so the
  /// report it answers counts all of them; [notice] tells the cashier when it
  /// went out, even if the app was closed by then. A delivery cycle starts
  /// at once.
  Future<void> closeShift(String shiftId, {DateTime? now, OutboxNotice? notice}) async {
    final shift = await shiftById(shiftId);
    if (shift == null || !shift.isOpen) return;
    await (_db.update(_db.shifts)..where((t) => t.id.equals(shiftId)))
        .write(ShiftsCompanion(closedAt: Value(now ?? DateTime.now())));
    final ids = await (_db.selectOnly(_db.orders)
          ..addColumns([_db.orders.id])
          ..where(_db.orders.shiftId.equals(shiftId))
          ..orderBy([OrderingTerm.asc(_db.orders.createdAt)]))
        .map((r) => r.read(_db.orders.id)!)
        .get();
    try {
      await _remote.closeShift(
        shiftId: shiftId,
        stallId: shift.stallId,
        orderIds: ids,
        notice: notice,
      );
    } on Object catch (e) {
      // Queued writes cannot fail like this; log and let the report show it.
      Log.w('Quầy: shift close not recorded in the outbox: $e');
    }
    try {
      await syncNow();
    } on Object catch (e) {
      Log.w('Quầy: delivery after shift close failed, the outbox retries: $e');
    }
  }

  /// The shift, if it is the signed-in account's: a delivery notice tapped
  /// after another cashier signed in does not open their report.
  Future<Shift?> shiftById(String id) async {
    final scope = await _scope();
    final row = await (_db.select(_db.shifts)..where((t) => t.id.equals(id) & _shiftOf(t, scope)))
        .getSingleOrNull();
    return row == null ? null : _toShift(row);
  }

  /// The shift's own count of what it sold, live.
  Stream<ShiftSummary?> watchShiftSummary(String shiftId) async* {
    final shift = await shiftById(shiftId);
    if (shift == null) {
      yield null;
      return;
    }
    yield* watchShiftOrders(shiftId).asyncMap((orders) async {
      final now = await shiftById(shiftId) ?? shift;
      return ShiftSummary.of(now, orders);
    });
  }

  /// Whether the shift's close still waits in the outbox (or the orders
  /// before it do): until it is delivered, the server's report is not final.
  Stream<bool> watchCloseInFlight(String shiftId) => _outbox
      .watchGroup('shift-$shiftId')
      .map((rows) => rows.any((r) => const ['pending', 'failed', 'syncing'].contains(r.status)));

  Future<ServerShiftReport?> serverReport(String shiftId) => _remote.fetchShiftReport(shiftId);

  Shift _toShift(ShiftRow r) =>
      Shift(id: r.id, stallId: r.stallId, openedAt: r.openedAt, closedAt: r.closedAt);

  // ── selling ───────────────────────────────────────────────────────────────

  /// Records a sale and sends its order and payment. Returns the order as it
  /// stands when this returns: `paid` online, `queued` offline, `soldOut` or
  /// `failed` when the server refused it at once.
  Future<PosOrder> sell({
    required Shift shift,
    required List<CartLine> cart,
    String payerAccountId = QuayDemo.payerAccountId,
    String payToken = QuayDemo.payToken,
    DateTime? now,
  }) async {
    if (cart.isEmpty) throw ArgumentError.value(cart, 'cart', 'is empty');
    final id = _uuid.v4();
    _selling.add(id);
    try {
      return await _sell(id, shift, cart, payerAccountId, payToken, now);
    } finally {
      _selling.remove(id);
    }
  }

  Future<PosOrder> _sell(
    String id,
    Shift shift,
    List<CartLine> cart,
    String payerAccountId,
    String payToken,
    DateTime? now,
  ) async {
    final total = cart.fold<int>(0, (s, l) => s + l.totalMinor);
    final scope = await _scope();
    if (scope == _nobody) throw StateError('Quầy: nobody is signed in');
    await _db.transaction(() async {
      await _db.into(_db.orders).insert(
        OrdersCompanion.insert(
          id: id,
          shiftId: shift.id,
          stallId: shift.stallId,
          createdAt: now ?? DateTime.now(),
          totalMinor: total,
          status: OrderStatus.queued.name,
          accountId: Value(scope),
        ),
      );
      for (final l in cart) {
        await _db.into(_db.orderLines).insert(
          OrderLinesCompanion.insert(
            orderId: id,
            itemId: l.item.id,
            name: l.item.name,
            qty: l.qty,
            unitPriceMinor: l.item.priceMinor,
          ),
        );
      }
    });

    try {
      final placed = await _remote.placeOrder(orderId: id, stallId: shift.stallId, lines: cart);
      final paid = await _remote.pay(
        orderId: id,
        payerAccountId: payerAccountId,
        payToken: payToken,
      );
      if (placed == WriteOutcome.delivered && paid == WriteOutcome.delivered) {
        await _setStatus(id, OrderStatus.paid);
      }
    } on ShopRejection catch (e) {
      await _setStatus(
        id,
        e.soldOut ? OrderStatus.soldOut : OrderStatus.failed,
        reason: e.toString(),
      );
    } on ShopUnavailable catch (e) {
      await _setStatus(id, OrderStatus.failed, reason: e.toString());
    }
    return (await order(id))!;
  }

  // ── orders ────────────────────────────────────────────────────────────────

  Future<PosOrder?> order(String id) async {
    final row = await (_db.select(_db.orders)..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) return null;
    final lines = await (_db.select(_db.orderLines)..where((t) => t.orderId.equals(id))).get();
    return _toOrder(row, lines);
  }

  /// The shift's sales, newest first: none if the shift is another
  /// account's (the orders route takes its id from the path).
  Stream<List<PosOrder>> watchShiftOrders(String shiftId) =>
      Stream.fromFuture(_scope()).asyncExpand((scope) => _watchShiftOrders(shiftId, scope));

  Stream<List<PosOrder>> _watchShiftOrders(String shiftId, String? scope) {
    final q = _db.select(_db.orders)
      ..where((t) => t.shiftId.equals(shiftId) & _orderOf(t, scope))
      ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]);
    return q.watch().asyncMap((rows) async {
      final ids = rows.map((r) => r.id).toList();
      final lines = ids.isEmpty
          ? <OrderLineRow>[]
          : await (_db.select(_db.orderLines)..where((t) => t.orderId.isIn(ids))).get();
      return [
        for (final r in rows) _toOrder(r, lines.where((l) => l.orderId == r.id).toList()),
      ];
    });
  }

  PosOrder _toOrder(OrderRow r, List<OrderLineRow> lines) => PosOrder(
    id: r.id,
    shiftId: r.shiftId,
    stallId: r.stallId,
    createdAt: r.createdAt,
    totalMinor: r.totalMinor,
    status: OrderStatus.values.byName(r.status),
    reason: r.reason,
    lines: [
      for (final l in lines)
        PosOrderLine(itemId: l.itemId, name: l.name, qty: l.qty, unitPriceMinor: l.unitPriceMinor),
    ],
  );

  Future<void> _setStatus(String id, OrderStatus status, {String? reason}) =>
      (_db.update(_db.orders)..where((t) => t.id.equals(id))).write(
        OrdersCompanion(status: Value(status.name), reason: Value(reason)),
      );

  // ── outbox → order status ─────────────────────────────────────────────────

  /// Updates every `queued` order from what the outbox did with its group:
  ///
  /// - no rows left: both writes were delivered → `paid`;
  /// - the order row was rejected: `soldOut` (or `failed`), and its payment
  ///   was cancelled by the outbox, so nobody was charged;
  /// - the order went through but the payment was rejected: `failed`;
  /// - otherwise it is still on its way: stays `queued`.
  ///
  /// Settled groups are removed from the outbox: their outcome now lives on
  /// the order, where the cashier sees it.
  ///
  /// Only the signed-in account's sales are settled, from its own outbox
  /// rows: another cashier's sales wait, unjudged, until they sign in again.
  Future<void> reconcile() async {
    final scope = await _scope();
    if (scope == _nobody) return;
    final queued = await (_db.select(_db.orders)
          ..where((t) => t.status.equals(OrderStatus.queued.name) & _orderOf(t, scope)))
        .get();
    if (queued.isEmpty) return;
    final rows = await _outbox.getItemsByStatuses(_allOutboxStatuses, account: scope);
    for (final o in queued) {
      if (_selling.contains(o.id)) continue;
      final group = ShopRemoteDataSourceImpl.groupOf(o.id);
      final mine = rows.where((r) => r.groupKey == group).toList();
      if (mine.isEmpty) {
        await _setStatus(o.id, OrderStatus.paid);
        continue;
      }
      if (mine.any((r) => const ['pending', 'failed', 'syncing'].contains(r.status))) continue;

      final orderRow = mine.where((r) => r.path == '/v1/shop/orders').firstOrNull;
      final payRow = mine.where((r) => r.path.endsWith('/pay')).firstOrNull;
      final OrderStatus status;
      final String? reason;
      if (orderRow != null) {
        reason = orderRow.lastError;
        status = (reason ?? '').contains(ShopErrorCodes.soldOut)
            ? OrderStatus.soldOut
            : OrderStatus.failed;
      } else {
        status = OrderStatus.failed;
        reason = payRow?.lastError;
      }
      await _setStatus(o.id, status, reason: reason);
      for (final r in mine) {
        await _outbox.deleteItem(r.id);
      }
      Log.d('Quầy: order ${o.id} settled as ${status.name} ($reason)');
    }
  }

  /// Reconciles whenever the outbox changes. Cancel the subscription when
  /// done.
  StreamSubscription<List<OutboxItem>> followOutbox() =>
      _outbox.watchByStatuses(_allOutboxStatuses).listen((_) => unawaited(reconcile()));

  /// Number of the signed-in account's writes still waiting in the outbox
  /// (all features).
  Stream<int> watchPendingWrites() => Stream.fromFuture(_scope()).asyncExpand(
    (scope) => _outbox
        .watchByStatuses(const ['pending', 'failed', 'syncing'], account: scope)
        .map((rows) => rows.length),
  );

  /// Tries to deliver the outbox now, then reconciles.
  Future<void> syncNow() async {
    await _syncNow();
    await reconcile();
  }
}
