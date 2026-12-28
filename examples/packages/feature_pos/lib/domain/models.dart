import 'package:equatable/equatable.dart';

/// Fake money only: every account and token comes from `tools/mock_server`.
abstract final class QuayDemo {
  /// The customer wallet a scanned QR would name (`acc_bob_vnd`).
  static const payerAccountId = 'acc_bob_vnd';

  /// The fake payment token that wallet's QR would carry.
  static const payToken = 'demo-pay-bob';

  /// OTA module with the menu banner, served by the mock server's fake CDN.
  static const bannerModule = 'quay_menu_banner';

  /// The stall with [id], or one named after the id when unknown.
  static Stall stallOf(String id) =>
      stalls.where((s) => s.id == id).firstOrNull ?? Stall(id: id, name: id);

  static const stalls = <Stall>[
    Stall(id: 'stall_a', name: 'A'),
    Stall(id: 'stall_b', name: 'B'),
  ];
}

class Stall extends Equatable {
  const Stall({required this.id, required this.name});

  final String id;
  final String name;

  @override
  List<Object?> get props => [id, name];
}

class MenuItem extends Equatable {
  const MenuItem({
    required this.id,
    required this.name,
    required this.priceMinor,
    required this.stock,
    required this.version,
  });

  final String id;
  final String name;

  /// VND has no minor unit: 35000 is 35.000đ.
  final int priceMinor;

  /// Stock as last seen from the server. The server decides; this is a hint.
  final int stock;
  final int version;

  bool get soldOut => stock <= 0;

  @override
  List<Object?> get props => [id, name, priceMinor, stock, version];
}

class CartLine extends Equatable {
  const CartLine({required this.item, required this.qty});

  final MenuItem item;
  final int qty;

  int get totalMinor => item.priceMinor * qty;

  CartLine withQty(int qty) => CartLine(item: item, qty: qty);

  @override
  List<Object?> get props => [item, qty];
}

/// Where an order stands, from the stall's point of view.
enum OrderStatus {
  /// Saved on the device; the order or its payment is still in the outbox.
  queued,

  /// The server accepted the order and the payment went through.
  paid,

  /// The server refused the order: another stall sold the last one. The
  /// payment was cancelled before it was sent, so nobody was charged.
  soldOut,

  /// Refused for another reason (shown with it). Nobody was charged unless
  /// the reason says the order went through and only the payment failed.
  failed,
}

class PosOrderLine extends Equatable {
  const PosOrderLine({
    required this.itemId,
    required this.name,
    required this.qty,
    required this.unitPriceMinor,
  });

  final String itemId;
  final String name;
  final int qty;
  final int unitPriceMinor;

  @override
  List<Object?> get props => [itemId, name, qty, unitPriceMinor];
}

class PosOrder extends Equatable {
  const PosOrder({
    required this.id,
    required this.shiftId,
    required this.stallId,
    required this.createdAt,
    required this.totalMinor,
    required this.status,
    this.reason,
    this.lines = const [],
  });

  final String id;
  final String shiftId;
  final String stallId;
  final DateTime createdAt;
  final int totalMinor;
  final OrderStatus status;

  /// Why the order is [OrderStatus.soldOut] or [OrderStatus.failed].
  final String? reason;
  final List<PosOrderLine> lines;

  /// Short code shown at the counter and in the kitchen.
  String get shortCode => id.substring(0, 4).toUpperCase();

  @override
  List<Object?> get props => [id, shiftId, stallId, createdAt, totalMinor, status, reason, lines];
}

class Shift extends Equatable {
  const Shift({
    required this.id,
    required this.stallId,
    required this.openedAt,
    this.closedAt,
  });

  final String id;
  final String stallId;
  final DateTime openedAt;
  final DateTime? closedAt;

  bool get isOpen => closedAt == null;

  @override
  List<Object?> get props => [id, stallId, openedAt, closedAt];
}

/// What a shift sold, counted on this device from its own order records.
class ShiftSummary extends Equatable {
  const ShiftSummary({
    required this.shift,
    this.orders = 0,
    this.paid = 0,
    this.paidTotalMinor = 0,
    this.soldOut = 0,
    this.failed = 0,
    this.queued = 0,
  });

  factory ShiftSummary.of(Shift shift, List<PosOrder> orders) {
    int count(OrderStatus s) => orders.where((o) => o.status == s).length;
    return ShiftSummary(
      shift: shift,
      orders: orders.length,
      paid: count(OrderStatus.paid),
      paidTotalMinor: orders
          .where((o) => o.status == OrderStatus.paid)
          .fold(0, (sum, o) => sum + o.totalMinor),
      soldOut: count(OrderStatus.soldOut),
      failed: count(OrderStatus.failed),
      queued: count(OrderStatus.queued),
    );
  }

  final Shift shift;
  final int orders;
  final int paid;
  final int paidTotalMinor;
  final int soldOut;
  final int failed;
  final int queued;

  @override
  List<Object?> get props => [shift, orders, paid, paidTotalMinor, soldOut, failed, queued];
}

/// What the server counted when the shift was closed
/// (`POST /v1/shop/shifts/{id}/close`).
class ServerShiftReport extends Equatable {
  const ServerShiftReport({
    required this.accepted,
    required this.paid,
    required this.paidTotalMinor,
    required this.missingOrderIds,
  });

  factory ServerShiftReport.fromJson(Map<String, dynamic> j) => ServerShiftReport(
    accepted: j['orders_accepted'] as int? ?? 0,
    paid: j['orders_paid'] as int? ?? 0,
    paidTotalMinor: j['paid_total_minor'] as int? ?? 0,
    missingOrderIds: [for (final id in j['missing_order_ids'] as List? ?? const []) '$id'],
  );

  final int accepted;
  final int paid;
  final int paidTotalMinor;

  /// Orders this device recorded that the server never accepted (sold out).
  final List<String> missingOrderIds;

  /// The server took exactly the money this device says it took.
  bool matches(ShiftSummary local) =>
      paid == local.paid && paidTotalMinor == local.paidTotalMinor;

  @override
  List<Object?> get props => [accepted, paid, paidTotalMinor, missingOrderIds];
}

/// `35000` → `35.000đ`. Done by hand so it does not depend on locale data.
String formatVnd(int amount) {
  final negative = amount < 0;
  final digits = amount.abs().toString();
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write('.');
    out.write(digits[i]);
  }
  return '${negative ? '-' : ''}$outđ';
}
