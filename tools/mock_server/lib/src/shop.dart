import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'envelope.dart';

/// Error codes of the pop-up shop ("Quầy") domain.
abstract final class ShopCodes {
  /// Not enough stock left for at least one line of the order.
  static const soldOut = 'shop.001';

  /// The order cannot be paid: unknown, or not in a payable state.
  static const notPayable = 'shop.002';

  /// The order is already paid (with another idempotency key).
  static const alreadyPaid = 'shop.003';

  /// The payment token does not belong to the payer account.
  static const badPayToken = 'shop.004';

  /// An order with this id already exists (sent with another key).
  static const duplicateOrder = 'shop.005';

  /// The status change is not allowed from the current status.
  static const badTransition = 'shop.006';
}

class MenuItem {
  MenuItem({
    required this.id,
    required this.name,
    required this.priceMinor,
    required this.stock,
  });

  final String id;
  final String name;
  final int priceMinor;
  int stock;

  /// Bumped on every stock change, so a client can tell its copy is stale.
  int version = 1;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'name': name,
    'price_minor': priceMinor,
    'currency': Shop.currency,
    'stock': stock,
    'version': version,
  };
}

class OrderLine {
  OrderLine(this.itemId, this.qty, this.unitPriceMinor);

  final String itemId;
  final int qty;
  final int unitPriceMinor;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'item_id': itemId,
    'qty': qty,
    'unit_price_minor': unitPriceMinor,
  };
}

class ShopOrder {
  ShopOrder({
    required this.id,
    required this.ownerId,
    required this.stallId,
    required this.lines,
    required this.createdAt,
  });

  final String id;
  final int ownerId;
  final String stallId;
  final List<OrderLine> lines;
  final DateTime createdAt;

  /// accepted -> preparing -> ready -> collected.
  String status = 'accepted';
  String? paymentTxnId;

  int get totalMinor =>
      lines.fold(0, (sum, l) => sum + l.qty * l.unitPriceMinor);

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'stall_id': stallId,
    'lines': lines.map((l) => l.toJson()).toList(),
    'total_minor': totalMinor,
    'currency': Shop.currency,
    'status': status,
    'paid': paymentTxnId != null,
    'payment_txn_id': paymentTxnId,
    'created_at': createdAt.toUtc().toIso8601String(),
  };
}

/// One entry of the order event log streamed to kitchens (SSE).
class ShopEvent {
  ShopEvent(this.id, this.ownerId, this.type, this.data);

  /// Strictly increasing; sent as the SSE `id:` so a client can resume with
  /// `Last-Event-ID`.
  final int id;
  final int ownerId;
  final String type;
  final Map<String, dynamic> data;
}

/// An OTA module served from the fake CDN: an SDUI JSON body and its SHA-256.
class ShopModule {
  ShopModule(this.name, this.version, this.body);

  final String name;
  int version;
  String body;

  String get checksum => sha256.convert(utf8.encode(body)).toString();
}

/// In-memory state of the pop-up shop: menu with stock, orders, the event log
/// kitchens subscribe to, and the OTA modules on the fake CDN.
///
/// Stock is decided here, never on a device: two stalls that both sold the
/// last item while offline both send their order, and the second one is
/// refused with [ShopCodes.soldOut] (HTTP 422, a permanent answer, so the
/// client's outbox does not retry it).
class Shop {
  Shop() {
    seed();
  }

  static const currency = 'VND';

  /// Account that receives the money for every order.
  static const merchantAccountId = 'acc_alice_vnd';

  /// Demo payment tokens: what a customer's wallet QR would carry. Fake.
  static const payTokens = <String, String>{
    'acc_bob_vnd': 'demo-pay-bob',
    'acc_alice_vnd': 'demo-pay-alice',
  };

  /// How many events are kept for `Last-Event-ID` replay.
  static const eventBuffer = 500;

  final Map<String, MenuItem> menu = <String, MenuItem>{};
  final Map<String, ShopOrder> orders = <String, ShopOrder>{};
  final List<ShopEvent> events = <ShopEvent>[];
  final Map<String, ShopModule> modules = <String, ShopModule>{};

  /// Closed shifts by id: the server's own count of what the shift sold.
  final Map<String, Map<String, dynamic>> shiftReports = <String, Map<String, dynamic>>{};
  int _eventSeq = 0;

  /// Called for every new event (the server pushes it to open streams).
  void Function(ShopEvent event)? onEvent;

  void seed() {
    shiftReports.clear();
    menu
      ..clear()
      ..addAll(<String, MenuItem>{
        for (final m in <MenuItem>[
          MenuItem(id: 'tra_dao', name: 'Trà đào', priceMinor: 35000, stock: 40),
          MenuItem(id: 'ca_phe_muoi', name: 'Cà phê muối', priceMinor: 39000, stock: 30),
          MenuItem(id: 'nuoc_mia', name: 'Nước mía', priceMinor: 20000, stock: 50),
          MenuItem(id: 'banh_mi', name: 'Bánh mì', priceMinor: 30000, stock: 25),
          // One left on purpose: two stalls selling it offline is scenario S6.
          MenuItem(id: 'ly_cuoi', name: 'Ly sưu tầm', priceMinor: 99000, stock: 1),
        ])
          m.id: m,
      });
    orders.clear();
    events.clear();
    _eventSeq = 0;
    modules
      ..clear()
      ..['quay_menu_banner'] = ShopModule(
        'quay_menu_banner',
        1,
        jsonEncode(_bannerLayout('Combo trà đào + bánh mì: 59.000đ')),
      );
  }

  static Map<String, dynamic> _bannerLayout(String text) => <String, dynamic>{
    'type': 'column',
    'props': <String, dynamic>{
      'children': <Map<String, dynamic>>[
        <String, dynamic>{
          'type': 'banner',
          'props': <String, dynamic>{'text': text},
        },
      ],
    },
  };

  /// Publishes a new version of a module (used by `POST /__modules`).
  ShopModule publishModule(String name, Map<String, dynamic> layout) {
    final body = jsonEncode(layout);
    final existing = modules[name];
    if (existing == null) {
      return modules[name] = ShopModule(name, 1, body);
    }
    return existing
      ..version += 1
      ..body = body;
  }

  Map<String, dynamic> catalogJson() => <String, dynamic>{
    'currency': currency,
    'merchant_account_id': merchantAccountId,
    'items': menu.values.map((m) => m.toJson()).toList(),
  };

  ShopOrder placeOrder({
    required int ownerId,
    required Map<String, dynamic> body,
    required DateTime now,
  }) {
    final id = body['order_id'];
    final stall = body['stall_id'];
    final rawLines = body['lines'];
    if (id is! String || id.isEmpty || stall is! String || rawLines is! List) {
      throw ApiFailure(400, Codes.badRequest, 'order_id, stall_id, lines required');
    }
    if (rawLines.isEmpty || rawLines.length > 50) {
      throw ApiFailure(400, Codes.badRequest, 'An order has 1 to 50 lines');
    }
    if (orders.containsKey(id)) {
      throw ApiFailure(422, ShopCodes.duplicateOrder, 'Order $id already exists');
    }

    // Validate every line before touching stock, so a refused order changes
    // nothing.
    final wanted = <String, int>{};
    for (final raw in rawLines) {
      if (raw is! Map) {
        throw ApiFailure(400, Codes.badRequest, 'Invalid line');
      }
      final itemId = raw['item_id'];
      final qty = raw['qty'];
      if (itemId is! String || qty is! int || qty <= 0 || qty > 99) {
        throw ApiFailure(400, Codes.badRequest, 'Invalid line');
      }
      if (!menu.containsKey(itemId)) {
        throw ApiFailure(422, Codes.unprocessable, 'Unknown item $itemId');
      }
      wanted[itemId] = (wanted[itemId] ?? 0) + qty;
    }
    final short = <String>[
      for (final e in wanted.entries)
        if (menu[e.key]!.stock < e.value) e.key,
    ];
    if (short.isNotEmpty) {
      throw ApiFailure(422, ShopCodes.soldOut, 'Sold out: ${short.join(',')}');
    }

    for (final e in wanted.entries) {
      final item = menu[e.key]!;
      item
        ..stock -= e.value
        ..version += 1;
    }
    final order = ShopOrder(
      id: id,
      ownerId: ownerId,
      stallId: stall,
      lines: <OrderLine>[
        for (final e in wanted.entries)
          OrderLine(e.key, e.value, menu[e.key]!.priceMinor),
      ],
      createdAt: now,
    );
    orders[id] = order;
    _emit(ownerId, 'order.created', order.toJson());
    for (final e in wanted.keys) {
      _emit(ownerId, 'stock.changed', menu[e]!.toJson());
    }
    return order;
  }

  /// The caller's orders, oldest first, with the id of the newest event they
  /// already include: a kitchen opens the stream from that id, so it neither
  /// misses an order placed meanwhile nor applies one twice. [openOnly]
  /// leaves out collected orders.
  Map<String, dynamic> listJson(int ownerId, {bool openOnly = false}) {
    final mine = orders.values
        .where((o) => o.ownerId == ownerId)
        // Insertion order is placement order.
        .where((o) => !openOnly || o.status != 'collected')
        .toList();
    return <String, dynamic>{
      'orders': mine.map((o) => o.toJson()).toList(),
      'last_event_id': lastEventId,
    };
  }

  /// Closes a shift and counts, from the server's own records, what its
  /// orders became: accepted, paid and the money taken. An order the server
  /// never accepted (refused for stock, or not delivered) is listed as
  /// missing. Closing the same shift again answers the same report.
  Map<String, dynamic> closeShift({
    required int ownerId,
    required String? shiftId,
    required Map<String, dynamic> body,
    required DateTime now,
  }) {
    if (shiftId == null || shiftId.isEmpty) {
      throw ApiFailure(400, Codes.badRequest, 'shift id required');
    }
    final existing = shiftReports[shiftId];
    if (existing != null) {
      if (existing['owner_id'] != ownerId) {
        throw ApiFailure(404, Codes.notFound, 'Unknown shift');
      }
      return existing;
    }
    final ids = body['order_ids'];
    final stall = body['stall_id'];
    if (ids is! List || stall is! String) {
      throw ApiFailure(400, Codes.badRequest, 'stall_id and order_ids required');
    }
    var accepted = 0;
    var paid = 0;
    var paidTotal = 0;
    final missing = <String>[];
    for (final raw in ids) {
      final order = raw is String ? orders[raw] : null;
      if (order == null || order.ownerId != ownerId) {
        missing.add('$raw');
        continue;
      }
      accepted++;
      if (order.paymentTxnId != null) {
        paid++;
        paidTotal += order.totalMinor;
      }
    }
    final report = <String, dynamic>{
      'owner_id': ownerId,
      'shift_id': shiftId,
      'stall_id': stall,
      'orders_accepted': accepted,
      'orders_paid': paid,
      'paid_total_minor': paidTotal,
      'currency': currency,
      'missing_order_ids': missing,
      'closed_at': now.toUtc().toIso8601String(),
    };
    shiftReports[shiftId] = report;
    return report;
  }

  ShopOrder orderOf(int ownerId, String? id) {
    final order = orders[id];
    if (order == null || order.ownerId != ownerId) {
      throw ApiFailure(404, Codes.notFound, 'Unknown order');
    }
    return order;
  }

  static const _next = <String, String>{
    'accepted': 'preparing',
    'preparing': 'ready',
    'ready': 'collected',
  };

  ShopOrder setStatus(int ownerId, String? id, Object? status) {
    final order = orderOf(ownerId, id);
    if (status is! String) {
      throw ApiFailure(400, Codes.badRequest, 'status required');
    }
    // Setting the current status again is a no-op, so a retried request is
    // harmless without an idempotency key.
    if (order.status == status) return order;
    if (_next[order.status] != status) {
      throw ApiFailure(
        422,
        ShopCodes.badTransition,
        'Cannot go from ${order.status} to $status',
      );
    }
    order.status = status;
    _emit(ownerId, 'order.status', order.toJson());
    return order;
  }

  void markPaid(ShopOrder order, String txnId) {
    order.paymentTxnId = txnId;
    _emit(order.ownerId, 'order.paid', order.toJson());
  }

  /// Events for [ownerId] after [afterId]. `null` when [afterId] is older
  /// than the buffer: the client missed events and must reload.
  List<ShopEvent>? eventsAfter(int ownerId, int afterId) {
    if (events.isNotEmpty && afterId < events.first.id - 1) return null;
    return events
        .where((e) => e.id > afterId && e.ownerId == ownerId)
        .toList();
  }

  int get lastEventId => _eventSeq;

  void _emit(int ownerId, String type, Map<String, dynamic> data) {
    final event = ShopEvent(++_eventSeq, ownerId, type, data);
    events.add(event);
    if (events.length > eventBuffer) events.removeAt(0);
    onEvent?.call(event);
  }
}
