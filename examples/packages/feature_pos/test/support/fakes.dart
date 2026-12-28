import 'package:core_network_api/realtime/i_realtime_channel.dart';
import 'package:feature_pos/data/platform/background_delivery.dart';
import 'package:feature_pos/data/remote/shop_remote_data_source.dart';
import 'package:feature_pos/data/repository/quay_repository.dart';
import 'package:feature_pos/domain/models.dart';
import 'package:flutter_base_core/network/outbox_notice.dart';
import 'package:mocktail/mocktail.dart';

import 'fake_channel.dart';

/// In-memory shop: answers at once, without HTTP, for widget and cubit tests.
class FakeShopRemote implements ShopRemoteDataSource {
  bool online = true;
  final orders = <String>[];
  final paid = <String>[];

  /// The channels the counter opened, newest last.
  final channels = <FakeRealtimeChannel>[];

  /// Shift closes sent, with their notices.
  final closes = <String, OutboxNotice?>{};
  ServerShiftReport? report;

  @override
  Future<WriteOutcome> closeShift({
    required String shiftId,
    required String stallId,
    required List<String> orderIds,
    OutboxNotice? notice,
  }) async {
    closes[shiftId] = notice;
    if (!online) return WriteOutcome.queued;
    report = ServerShiftReport(
      accepted: orders.where(orderIds.contains).length,
      paid: paid.where(orderIds.contains).length,
      paidTotalMinor: 0,
      missingOrderIds: const [],
    );
    return WriteOutcome.delivered;
  }

  @override
  Future<ServerShiftReport?> fetchShiftReport(String shiftId) async {
    if (!online) throw const ShopUnavailable('connectionError');
    return closes.containsKey(shiftId) ? report : null;
  }

  @override
  IRealtimeChannel openStream() {
    final c = FakeRealtimeChannel();
    channels.add(c);
    return c;
  }

  static const menu = [
    MenuItem(id: 'tra_dao', name: 'Trà đào', priceMinor: 35000, stock: 40, version: 1),
    MenuItem(id: 'banh_mi', name: 'Bánh mì', priceMinor: 30000, stock: 25, version: 1),
    MenuItem(id: 'ly_cuoi', name: 'Ly sưu tầm', priceMinor: 99000, stock: 0, version: 3),
  ];

  @override
  Future<List<MenuItem>> fetchCatalog() async {
    if (!online) throw const ShopUnavailable('connectionError');
    return menu;
  }

  @override
  Future<WriteOutcome> placeOrder({
    required String orderId,
    required String stallId,
    required List<CartLine> lines,
  }) async {
    if (!online) return WriteOutcome.queued;
    if (lines.any((l) => l.item.id == 'ly_cuoi')) {
      throw const ShopRejection('shop.001', 'Sold out: ly_cuoi');
    }
    orders.add(orderId);
    return WriteOutcome.delivered;
  }

  @override
  Future<WriteOutcome> pay({
    required String orderId,
    required String payerAccountId,
    required String payToken,
  }) async {
    if (!online) return WriteOutcome.queued;
    paid.add(orderId);
    return WriteOutcome.delivered;
  }
}

class MockSyncTrigger extends Mock implements OutboxSyncTrigger {}

/// Records what the counter asked of the OS.
class FakeBackgroundDelivery extends Fake implements BackgroundDelivery {
  int asked = 0;
  int scheduled = 0;

  @override
  Future<void> askToNotify() async => asked++;

  @override
  Future<void> scheduleSoon() async => scheduled++;
}
