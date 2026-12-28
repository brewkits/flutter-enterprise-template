import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:core_network_api/i_rest_client.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:feature_pos/data/local/quay_database.dart';
import 'package:feature_pos/data/remote/shop_remote_data_source.dart';
import 'package:feature_pos/data/repository/quay_repository.dart';
import 'package:flutter_base_core/network/interceptor/idempotency_interceptor.dart';
import 'package:flutter_base_core/network/interceptor/offline_write_interceptor.dart';
import 'package:core_domain/storage/storage_key.dart';
import 'package:core_global_states/token_cache.dart';
import 'package:flutter_base_core/network/outbox_account.dart';
import 'package:flutter_base_core/network/outbox_notice.dart';
import 'package:flutter_base_testing/flutter_base_testing.dart';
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

/// Notices the worker would show as notifications.
class RecordingNoticeSink implements IOutboxNoticeSink {
  final shown = <OutboxNotice>[];

  @override
  Future<void> show(OutboxNotice notice) async => shown.add(notice);
}

class _Client implements IRestClient {
  _Client(this.dio);

  final Dio dio;

  @override
  Dio getDio({String? customUrl, bool isUpload = false}) => dio;

  @override
  Dio getDioForDownload() => dio;
}

/// Quầy's real data stack (repository, both databases, the base outbox and
/// its worker, the outbox and idempotency interceptors) against the stateful
/// mock server. Signing is off: the chaos tests in flutter_base_core cover
/// the full interceptor chain.
class QuayHarness {
  QuayHarness._(this.server, this.connectivity, this.baseDb, this.quayDb, this.dio);

  final MockServer server;
  final FakeConnectivity connectivity;
  final LocalDatabase baseDb;
  final QuayDatabase quayDb;
  final Dio dio;
  OutboxSyncWorker? _worker;
  final notices = RecordingNoticeSink();
  OutboxSyncWorker get worker => _worker!;
  late QuayRepository repo;

  /// The device's session, as the app keeps it: the token, and whose
  /// outbox rows and Quầy data are the signed-in account's.
  final storage = InMemoryLocalStorage();
  final tokenCache = TokenCache();
  late final account = OutboxAccount(storage, tokenCache);

  static Future<QuayHarness> start() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = null;
    final server = await MockServer.start(
      config: const ServerConfig(requireHmac: false, requireApiKey: false),
    );
    final connectivity = FakeConnectivity();
    final baseDb = LocalDatabase.forTesting(NativeDatabase.memory());
    final quayDb = QuayDatabase.forTesting(NativeDatabase.memory());
    final dio = Dio(BaseOptions(baseUrl: server.baseUri.toString()));
    final h = QuayHarness._(server, connectivity, baseDb, quayDb, dio);
    dio.interceptors.addAll([
      InterceptorsWrapper(
        onRequest: (o, handler) {
          // Offline: fail like a real socket would, without the network.
          if (!connectivity.online && o.extra['offline_write'] != true) {
            return handler.reject(
              DioException(requestOptions: o, type: DioExceptionType.connectionError),
            );
          }
          if (h._token != null) o.headers['Authorization'] = 'Bearer ${h._token}';
          handler.next(o);
        },
      ),
      OfflineWriteInterceptor(
        outboxDao: baseDb.outboxDao,
        connectivity: connectivity,
        account: h.account,
      ),
      IdempotencyInterceptor(),
      // The worker replays queued rows without offline_write; offline it must
      // not reach the server either.
      InterceptorsWrapper(
        onRequest: (o, handler) => connectivity.online
            ? handler.next(o)
            : handler.reject(DioException(requestOptions: o, type: DioExceptionType.connectionError)),
      ),
    ]);
    await h.login('alice@example.com');
    h.restart();
    return h;
  }

  String? _token;

  /// Signs [email] in as the app does: the token in storage and in
  /// [tokenCache], and the account its writes and Quầy data belong to.
  Future<void> login(String email) async {
    final r = await dio.post<Map<String, dynamic>>(
      '/v1/auth/login',
      data: {'email': email, 'password': 'password123'},
    );
    final token = (r.data!['data'] as Map<String, dynamic>)['access_token'] as String;
    await storage.write(StorageKey.userAccessToken, token);
    await storage.write(StorageKey.outboxAccount, OutboxAccount.accountForUser(email));
    tokenCache.set(token);
    _token = token;
  }

  /// Signs out as the base's logout does on the device: the token is gone,
  /// the outbox and Quầy's tables are kept.
  Future<void> logout() async {
    tokenCache.invalidate();
    _token = null;
    await storage.clearSession();
  }

  /// A new worker and repository on the same databases, as after the app was
  /// killed and opened again.
  void restart() {
    _worker?.dispose();
    _worker = OutboxSyncWorker(
      baseDb,
      _Client(dio),
      connectivity,
      noticeSink: notices,
      account: account,
      tokenCache: tokenCache,
    );
    repo = QuayRepository(
      quayDb,
      ShopRemoteDataSourceImpl(_Client(dio)),
      baseDb.outboxDao,
      OutboxSyncTrigger(worker, connectivity),
      account: account,
    );
  }

  int balance(String account) => server.ledger.accounts[account]!.balanceMinor;

  Future<void> dispose() async {
    _worker?.dispose();
    await baseDb.close();
    await quayDb.close();
    await server.close();
  }
}
