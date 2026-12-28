import 'package:equatable/equatable.dart';

/// Where an order stands in the kitchen. Same names as the server's.
enum KitchenStatus {
  /// Placed at a counter; nobody has started it.
  accepted,

  /// Someone is making it.
  preparing,

  /// Made; waiting at the pass for the customer.
  ready,

  /// Handed over. Leaves the board.
  collected;

  static KitchenStatus? parse(Object? raw) {
    for (final s in values) {
      if (s.name == raw) return s;
    }
    return null;
  }

  /// The status a tap moves the order to, or `null` at the end.
  KitchenStatus? get next => index + 1 < values.length ? values[index + 1] : null;

  bool isAtLeast(KitchenStatus other) => index >= other.index;
}

class KitchenLine extends Equatable {
  const KitchenLine({required this.itemId, required this.qty});

  final String itemId;
  final int qty;

  @override
  List<Object?> get props => [itemId, qty];
}

/// One ticket on the board.
class KitchenOrder extends Equatable {
  const KitchenOrder({
    required this.id,
    required this.stallId,
    required this.lines,
    required this.status,
    required this.paid,
    required this.createdAt,
    this.sending,
  });

  /// Reads the order JSON the server sends in lists and in events.
  factory KitchenOrder.fromJson(Map<String, dynamic> json) => KitchenOrder(
    id: json['id'] as String,
    stallId: json['stall_id'] as String? ?? '',
    lines: [
      for (final l in (json['lines'] as List? ?? const []).cast<Map<String, dynamic>>())
        KitchenLine(itemId: l['item_id'] as String, qty: l['qty'] as int),
    ],
    status: KitchenStatus.parse(json['status']) ?? KitchenStatus.accepted,
    paid: json['paid'] == true,
    createdAt: DateTime.tryParse(json['created_at'] as String? ?? '')?.toLocal() ?? DateTime.now(),
  );

  final String id;
  final String stallId;
  final List<KitchenLine> lines;

  /// What the server last said.
  final KitchenStatus status;
  final bool paid;
  final DateTime createdAt;

  /// The status this device moved the order to and has not seen the server
  /// confirm yet (sent, or waiting in the outbox). The board shows the order
  /// there already.
  final KitchenStatus? sending;

  /// Where the board shows the order.
  KitchenStatus get shown => sending ?? status;

  /// Short label for the ticket: the first 4 characters of the order id,
  /// the same code the till shows the customer (Quầy's `Order.shortCode`).
  String get shortId => (id.length <= 4 ? id : id.substring(0, 4)).toUpperCase();

  int get itemCount => lines.fold(0, (n, l) => n + l.qty);

  KitchenOrder copyWith({KitchenStatus? status, bool? paid, KitchenStatus? Function()? sending}) => KitchenOrder(
    id: id,
    stallId: stallId,
    lines: lines,
    status: status ?? this.status,
    paid: paid ?? this.paid,
    createdAt: createdAt,
    sending: sending != null ? sending() : this.sending,
  );

  @override
  List<Object?> get props => [id, stallId, lines, status, paid, createdAt, sending];
}

/// Orders on the board and the id of the newest event they include.
class KitchenSnapshot {
  const KitchenSnapshot(this.orders, this.lastEventId);

  final List<KitchenOrder> orders;
  final int lastEventId;
}
