import 'package:core_error/core_error.dart';
import 'package:core_network_api/base_remote_data_source.dart';
import 'package:core_network_api/i_rest_client.dart';
import 'package:core_network_api/realtime/i_realtime_channel.dart';
import 'package:core_network_api/realtime/sse_channel.dart';
import 'package:dio/dio.dart';
import 'package:feature_pos/domain/models.dart';
import 'package:flutter_base_core/network/outbox_notice.dart';
import 'package:flutter_base_core/network/interceptor/offline_write_interceptor.dart';
import 'package:injectable/injectable.dart';

/// What happened to a write the counter sent.
enum WriteOutcome {
  /// The server answered 2xx: it is done.
  delivered,

  /// The device is offline (or the request waits behind its group): it is in
  /// the outbox and will be delivered later, exactly once.
  queued,
}

/// The server permanently refused a write (HTTP 4xx with an error code).
class ShopRejection implements Exception {
  const ShopRejection(this.code, this.message);

  final String code;
  final String message;

  bool get soldOut => code == ShopErrorCodes.soldOut;

  @override
  String toString() => '$code $message';
}

/// The write neither went through nor was queued (e.g. HTTP 500). Nothing was
/// charged; the cashier may try again.
class ShopUnavailable implements Exception {
  const ShopUnavailable(this.detail);

  final String detail;

  @override
  String toString() => detail;
}

abstract final class ShopErrorCodes {
  static const soldOut = 'shop.001';
}

abstract class ShopRemoteDataSource {
  Future<List<MenuItem>> fetchCatalog();

  /// POST the order. Group `order-<id>` and key `order-<id>`: the payment
  /// waits behind it, and a replay never creates a second order.
  Future<WriteOutcome> placeOrder({
    required String orderId,
    required String stallId,
    required List<CartLine> lines,
  });

  /// POST the payment. Same group as its order, key `pay-<id>`: a refused
  /// order cancels it, and a replay never charges twice.
  Future<WriteOutcome> pay({
    required String orderId,
    required String payerAccountId,
    required String payToken,
  });

  /// Closes the shift on the server. Always goes through the outbox
  /// (`outbox_always`), so it is delivered after every order and payment
  /// queued before it; [notice] is shown when it is, even by the background
  /// task. Key `close-<id>`: a replay answers the same report.
  Future<WriteOutcome> closeShift({
    required String shiftId,
    required String stallId,
    required List<String> orderIds,
    OutboxNotice? notice,
  });

  /// The server's report of a closed shift, or `null` while it is not closed
  /// there yet. Throws [ShopUnavailable] when the server cannot be reached.
  Future<ServerShiftReport?> fetchShiftReport(String shiftId);

  /// The live order event stream; the counter reads `stock.changed` from it,
  /// so a sale at another stall shows here at once.
  IRealtimeChannel openStream();
}

/// Goes through [BaseRemoteDataSource] like any feature: the envelope is
/// unwrapped there, errors arrive as `ApiException` with a code, and an
/// outbox hand-off as `QueuedOfflineException`.
@LazySingleton(as: ShopRemoteDataSource)
class ShopRemoteDataSourceImpl extends BaseRemoteDataSource
    implements ShopRemoteDataSource {
  ShopRemoteDataSourceImpl(this._client) : super(_client);

  final IRestClient _client;

  static String groupOf(String orderId) => 'order-$orderId';

  @override
  Future<WriteOutcome> closeShift({
    required String shiftId,
    required String stallId,
    required List<String> orderIds,
    OutboxNotice? notice,
  }) => _write(
    '/v1/shop/shifts/$shiftId/close',
    group: 'shift-$shiftId',
    key: 'close-$shiftId',
    body: <String, dynamic>{'stall_id': stallId, 'order_ids': orderIds},
    extra: <String, dynamic>{
      OfflineWriteInterceptor.alwaysQueueExtra: true,
      OfflineWriteInterceptor.noticeExtra: ?notice,
    },
  );

  @override
  Future<ServerShiftReport?> fetchShiftReport(String shiftId) async {
    try {
      final res = await get('/v1/shop/shifts/$shiftId');
      return ServerShiftReport.fromJson(res.data as Map<String, dynamic>? ?? const {});
    } on ApiException catch (e) {
      if (e.httpCode == 404) return null;
      throw ShopUnavailable(_describe(e));
    }
  }

  @override
  IRealtimeChannel openStream() =>
      // A stream needs the Dio itself; SseChannel signs and authenticates
      // through it like any request.
      // ignore: no_direct_dio_in_feature
      SseChannel(dio: _client.getDio(), path: '/v1/shop/orders/stream');

  @override
  Future<List<MenuItem>> fetchCatalog() async {
    final res = await get('/v1/shop/catalog', cacheOffline: true);
    final data = res.data as Map<String, dynamic>? ?? const {};
    final items = (data['items'] as List? ?? const []).cast<Map<String, dynamic>>();
    return [
      for (final i in items)
        MenuItem(
          id: i['id'] as String,
          name: i['name'] as String,
          priceMinor: i['price_minor'] as int,
          stock: i['stock'] as int,
          version: i['version'] as int,
        ),
    ];
  }

  @override
  Future<WriteOutcome> placeOrder({
    required String orderId,
    required String stallId,
    required List<CartLine> lines,
  }) => _write(
    '/v1/shop/orders',
    group: groupOf(orderId),
    key: 'order-$orderId',
    body: <String, dynamic>{
      'order_id': orderId,
      'stall_id': stallId,
      'lines': [
        for (final l in lines)
          {'item_id': l.item.id, 'qty': l.qty, 'seen_version': l.item.version},
      ],
    },
  );

  @override
  Future<WriteOutcome> pay({
    required String orderId,
    required String payerAccountId,
    required String payToken,
  }) => _write(
    '/v1/shop/orders/$orderId/pay',
    group: groupOf(orderId),
    key: 'pay-$orderId',
    body: <String, dynamic>{'payer_account_id': payerAccountId, 'pay_token': payToken},
  );

  Future<WriteOutcome> _write(
    String path, {
    required String group,
    required String key,
    required Map<String, dynamic> body,
    Map<String, dynamic> extra = const {},
  }) async {
    try {
      await post(
        path,
        data: body,
        options: Options(
          extra: <String, dynamic>{
            'offline_write': true,
            OfflineWriteInterceptor.groupExtra: group,
            // Read by IdempotencyInterceptor and stored with an outbox row,
            // so every attempt of this write carries the same key.
            'idempotency_key': key,
            ...extra,
          },
        ),
      );
      return WriteOutcome.delivered;
    } on QueuedOfflineException {
      return WriteOutcome.queued;
    } on ApiException catch (e) {
      final status = e.httpCode;
      // A 4xx is the server refusing this write (sold out is 422 shop.001);
      // 408, 429, 5xx and no connection may be tried again.
      if (status != null && status >= 400 && status < 500 && status != 408 && status != 429) {
        throw ShopRejection(e.code?.code ?? 'HTTP $status', e.message ?? '');
      }
      throw ShopUnavailable(_describe(e));
    }
  }

  static String _describe(ApiException e) =>
      e.httpCode != null ? 'HTTP ${e.httpCode}' : (e.code?.code ?? 'network');
}
