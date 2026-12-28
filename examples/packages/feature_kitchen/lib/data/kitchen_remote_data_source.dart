import 'package:core_error/core_error.dart';
import 'package:core_network_api/base_remote_data_source.dart';
import 'package:core_network_api/i_rest_client.dart';
import 'package:core_network_api/realtime/i_realtime_channel.dart';
import 'package:core_network_api/realtime/sse_channel.dart';
import 'package:dio/dio.dart';
import 'package:feature_kitchen/domain/kitchen_models.dart';
import 'package:flutter_base_core/network/interceptor/offline_write_interceptor.dart';
import 'package:injectable/injectable.dart';

/// What happened to a status change the kitchen sent.
enum StatusWrite {
  /// The server took it.
  delivered,

  /// Offline (or behind an earlier change of the same order): it waits in
  /// the outbox and goes out later, in order.
  queued,
}

/// The server refused a status change (for example another device moved the
/// order first). The board takes the server's state from the stream.
class KitchenRejection implements Exception {
  const KitchenRejection(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => '$code $message';
}

/// The change neither went through nor was queued (e.g. HTTP 500).
class KitchenUnavailable implements Exception {
  const KitchenUnavailable(this.detail);

  final String detail;

  @override
  String toString() => detail;
}

abstract class KitchenRemoteDataSource {
  /// Open orders and the id of the newest event they include.
  Future<KitchenSnapshot> fetchOpenOrders();

  /// Item names by id, for the tickets.
  Future<Map<String, String>> fetchItemNames();

  /// Moves [orderId] to [status]. Group `kitchen-<id>`: two quick taps on one
  /// order reach the server in order, even after a stretch offline.
  Future<StatusWrite> setStatus(String orderId, KitchenStatus status);

  /// The live event stream of the caller's orders, resuming after
  /// [lastEventId].
  IRealtimeChannel openStream({String? lastEventId});
}

/// Request/response calls go through [BaseRemoteDataSource] (envelope,
/// coded errors, outbox hand-off); only the stream uses the Dio itself.
@LazySingleton(as: KitchenRemoteDataSource)
class KitchenRemoteDataSourceImpl extends BaseRemoteDataSource
    implements KitchenRemoteDataSource {
  KitchenRemoteDataSourceImpl(this._client) : super(_client);

  final IRestClient _client;

  static const streamPath = '/v1/shop/orders/stream';

  static String groupOf(String orderId) => 'kitchen-$orderId';

  @override
  Future<KitchenSnapshot> fetchOpenOrders() async {
    final res = await get('/v1/shop/orders', params: const {'open': 'true'});
    final data = res.data as Map<String, dynamic>? ?? const {};
    return KitchenSnapshot(
      [
        for (final o in (data['orders'] as List? ?? const []).cast<Map<String, dynamic>>()) KitchenOrder.fromJson(o),
      ],
      data['last_event_id'] as int? ?? 0,
    );
  }

  @override
  Future<Map<String, String>> fetchItemNames() async {
    final res = await get('/v1/shop/catalog', cacheOffline: true);
    final data = res.data as Map<String, dynamic>? ?? const {};
    return {
      for (final i in (data['items'] as List? ?? const []).cast<Map<String, dynamic>>())
        i['id'] as String: i['name'] as String,
    };
  }

  @override
  Future<StatusWrite> setStatus(String orderId, KitchenStatus status) async {
    try {
      await post(
        '/v1/shop/orders/$orderId/status',
        data: <String, dynamic>{'status': status.name},
        options: Options(
          extra: <String, dynamic>{
            'offline_write': true,
            OfflineWriteInterceptor.groupExtra: groupOf(orderId),
            'idempotency_key': 'status-$orderId-${status.name}',
          },
        ),
      );
      return StatusWrite.delivered;
    } on QueuedOfflineException {
      return StatusWrite.queued;
    } on ApiException catch (e) {
      final status = e.httpCode;
      if (status != null && status >= 400 && status < 500 && status != 408 && status != 429) {
        throw KitchenRejection(e.code?.code ?? 'HTTP $status', e.message ?? '');
      }
      throw KitchenUnavailable(status != null ? 'HTTP $status' : (e.code?.code ?? 'network'));
    }
  }

  @override
  IRealtimeChannel openStream({String? lastEventId}) =>
      // A stream needs the Dio itself; SseChannel signs and authenticates
      // through it like any request.
      // ignore: no_direct_dio_in_feature
      SseChannel(dio: _client.getDio(), path: streamPath, lastEventId: lastEventId);
}
