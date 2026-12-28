import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:core_network_api/i_rest_client.dart';
import 'package:core_network_api/realtime/i_realtime_channel.dart';
import 'package:core_network_api/realtime/sse_channel.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:feature_kitchen/data/kitchen_remote_data_source.dart';
import 'package:feature_kitchen/presentation/kitchen_board_cubit.dart';
import 'package:flutter_base_core/network/interceptor/idempotency_interceptor.dart';
import 'package:flutter_base_core/network/interceptor/offline_write_interceptor.dart';
import 'package:flutter_base_core/network/outbox_sync_worker.dart';
import 'package:flutter_base_core/storage/database/app_database.dart';
import 'package:flutter_base_mock_server/mock_server.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeConnectivity implements Connectivity {
  List<ConnectivityResult> _now = [ConnectivityResult.wifi];
  final _ctrl = StreamController<List<ConnectivityResult>>.broadcast();

  bool get online => !_now.contains(ConnectivityResult.none);

  set online(bool v) {
    _now = v ? [ConnectivityResult.wifi] : [ConnectivityResult.none];
    _ctrl.add(_now);
  }

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => _now;

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged => _ctrl.stream;
}

class _Client implements IRestClient {
  _Client(this.dio);

  final Dio dio;

  @override
  Dio getDio({String? customUrl, bool isUpload = false}) => dio;

  @override
  Dio getDioForDownload() => dio;
}

/// The real remote data source, with a short reconnect backoff so tests
/// do not wait a second per drop.
class _FastRemote extends KitchenRemoteDataSourceImpl {
  _FastRemote(this._dio) : super(_Client(_dio));

  final Dio _dio;

  @override
  IRealtimeChannel openStream({String? lastEventId}) => SseChannel(
    dio: _dio,
    path: KitchenRemoteDataSourceImpl.streamPath,
    lastEventId: lastEventId,
    minBackoff: const Duration(milliseconds: 40),
    maxBackoff: const Duration(milliseconds: 200),
  );
}

/// The kitchen's real stack (remote data source, SSE channel, base outbox and
/// worker, outbox and idempotency interceptors) against the mock server, plus
/// a "counter" client that places orders as another device would.
class KitchenHarness {
  KitchenHarness._(this.server, this.connectivity, this.baseDb, this.dio, this.counter);

  final MockServer server;
  final FakeConnectivity connectivity;
  final LocalDatabase baseDb;

  /// The kitchen tablet's Dio.
  final Dio dio;

  /// Another device of the same shop (the counter), always online.
  final Dio counter;
  late final OutboxSyncWorker worker;
  late final KitchenRemoteDataSource remote;

  static Future<KitchenHarness> start() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = null;
    final server = await MockServer.start(
      config: const ServerConfig(requireHmac: false, requireApiKey: false),
    );
    final connectivity = FakeConnectivity();
    final baseDb = LocalDatabase.forTesting(NativeDatabase.memory());
    final dio = Dio(BaseOptions(baseUrl: server.baseUri.toString()));
    final counter = Dio(BaseOptions(baseUrl: server.baseUri.toString()));
    final h = KitchenHarness._(server, connectivity, baseDb, dio, counter);
    final kitchenToken = await h._login(dio);
    final counterToken = await h._login(counter);
    counter.interceptors.add(
      InterceptorsWrapper(
        onRequest: (o, handler) {
          o.headers['Authorization'] = 'Bearer $counterToken';
          handler.next(o);
        },
      ),
    );
    dio.interceptors.addAll([
      InterceptorsWrapper(
        onRequest: (o, handler) {
          if (!connectivity.online && o.extra['offline_write'] != true) {
            return handler.reject(
              DioException(requestOptions: o, type: DioExceptionType.connectionError),
            );
          }
          o.headers['Authorization'] = 'Bearer $kitchenToken';
          handler.next(o);
        },
      ),
      OfflineWriteInterceptor(outboxDao: baseDb.outboxDao, connectivity: connectivity),
      IdempotencyInterceptor(),
      InterceptorsWrapper(
        onRequest: (o, handler) => connectivity.online
            ? handler.next(o)
            : handler.reject(DioException(requestOptions: o, type: DioExceptionType.connectionError)),
      ),
    ]);
    h
      ..worker = OutboxSyncWorker(baseDb, _Client(dio), connectivity)
      ..remote = _FastRemote(dio);
    return h;
  }

  Future<String> _login(Dio d) async {
    final r = await d.post<Map<String, dynamic>>(
      '/v1/auth/login',
      data: {'email': 'alice@example.com', 'password': 'password123'},
    );
    return (r.data!['data'] as Map<String, dynamic>)['access_token'] as String;
  }

  KitchenBoardCubit board() => KitchenBoardCubit(remote);

  /// The counter places an order (as stall [stall]).
  Future<void> order(String id, Map<String, int> lines, {String stall = 'stall_a'}) => counter.post<dynamic>(
    '/v1/shop/orders',
    data: {
      'order_id': id,
      'stall_id': stall,
      'lines': [
        for (final e in lines.entries) {'item_id': e.key, 'qty': e.value},
      ],
    },
    options: Options(headers: {'X-Idempotency-Key': 'order-$id'}),
  );

  /// Another kitchen device moves an order.
  Future<void> move(String id, String status) =>
      counter.post<dynamic>('/v1/shop/orders/$id/status', data: {'status': status});

  String serverStatus(String id) => server.shop.orders[id]!.status;

  Future<void> dispose() async {
    worker.dispose();
    await baseDb.close();
    await server.close();
  }
}

/// Waits until [cubit]'s state passes [test].
Future<KitchenBoardState> until(
  KitchenBoardCubit cubit,
  bool Function(KitchenBoardState s) test, {
  Duration timeout = const Duration(seconds: 5),
}) async {
  if (test(cubit.state)) return cubit.state;
  return cubit.stream.firstWhere(test).timeout(timeout);
}
