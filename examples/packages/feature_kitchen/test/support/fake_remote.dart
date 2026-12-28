import 'package:core_network_api/realtime/i_realtime_channel.dart';
import 'package:feature_kitchen/data/kitchen_remote_data_source.dart';
import 'package:feature_kitchen/domain/kitchen_models.dart';

import 'fake_channel.dart';

/// In-memory kitchen backend for widget tests: answers at once, no HTTP.
class FakeKitchenRemote implements KitchenRemoteDataSource {
  FakeKitchenRemote(this.orders);

  List<KitchenOrder> orders;
  int lastEventId = 10;
  bool online = true;

  /// Statuses a move is refused for (another device got there first).
  final refuse = <String>{};
  final moves = <String>[];
  final channels = <FakeRealtimeChannel>[];

  FakeRealtimeChannel get channel => channels.last;

  @override
  Future<KitchenSnapshot> fetchOpenOrders() async {
    if (!online) throw const KitchenUnavailable('connectionError');
    return KitchenSnapshot(orders, lastEventId);
  }

  @override
  Future<Map<String, String>> fetchItemNames() async => const {
    'tra_dao': 'Trà đào',
    'banh_mi': 'Bánh mì',
  };

  @override
  Future<StatusWrite> setStatus(String orderId, KitchenStatus status) async {
    if (refuse.contains(orderId)) throw const KitchenRejection('shop.006', 'bad transition');
    if (!online) return StatusWrite.queued;
    moves.add('$orderId:${status.name}');
    return StatusWrite.delivered;
  }

  @override
  IRealtimeChannel openStream({String? lastEventId}) {
    final c = FakeRealtimeChannel();
    channels.add(c);
    return c;
  }
}

KitchenOrder ticket(String id, {KitchenStatus status = KitchenStatus.accepted, String item = 'tra_dao', int qty = 1}) =>
    KitchenOrder(
      id: id,
      stallId: 'stall_a',
      lines: [KitchenLine(itemId: item, qty: qty)],
      status: status,
      paid: false,
      createdAt: DateTime(2026, 12, 20, 9, int.parse(id.replaceAll(RegExp(r'\D'), '').padLeft(1, '0'))),
    );
