import 'dart:io';

import 'package:flutter_base_mock_server/mock_server.dart' hide TokenPair;
import 'package:core_domain/constants/enum/language.dart';
import 'package:core_domain/domain/session_signing_key.dart';
import 'package:core_network_api/request_signing.dart';
import 'package:core_domain/storage/storage_key.dart';
import 'package:core_error/core_error.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show QueryExecutor;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_base_core/app/core_global.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/network/i_token_refresher.dart';
import 'package:flutter_base_core/network/interceptor/hmac_interceptor.dart';
import 'package:flutter_base_core/network/outbox_monitor.dart';
import 'package:flutter_base_core/network/outbox_sync_worker.dart';
import 'package:flutter_base_core/network/pinning_store.dart';
import 'package:flutter_base_core/network/rest_client.dart';
import 'package:flutter_base_core/network/session_repository.dart';
import 'package:flutter_base_core/network/token_cache.dart';
import 'package:flutter_base_core/network/token_refresh_lease.dart';
import 'package:flutter_base_core/presentation/global_states/language_cubit.dart';
import 'package:flutter_base_core/storage/database/app_database.dart';
import 'package:flutter_base_core/app/app_status_repository.dart';
import 'package:flutter_base_core/utils/device_util.dart';
import 'package:flutter_base_testing/flutter_base_testing.dart';
import 'package:flutter_test/flutter_test.dart';

export 'package:flutter_base_testing/flutter_base_testing.dart' show FakeConnectivity;
import 'package:mocktail/mocktail.dart';

/// In-memory [LocalStorage]; from flutter_base_testing.
typedef FakeStorage = InMemoryLocalStorage;

class _MockDeviceUtil extends Mock implements DeviceUtil {}

class _MockLanguageCubit extends Mock implements LanguageCubit {}

class _MockPinningStore extends Mock implements PinningStore {
  @override
  List<String> get effectiveFingerprints => const <String>[];
}

class _TestEnvironment extends Fake implements IEnvironment {
  _TestEnvironment(this._apiUrl, this._key);

  final String _apiUrl;
  final String _key;

  @override
  String get apiUrl => _apiUrl;
  @override
  String get appName => 'ChaosTest';
  @override
  String get xApiKey => _key;
  // Not dev/demo: those flavors add the static MockInterceptor; not production:
  // that would require SSL pinning. Staging exercises the real interceptor chain.
  @override
  Flavor get flavor => Flavor.staging;
}

/// Mirrors feature_auth's AuthTokenRefresher (which lives in a feature package
/// core cannot import): POST the stored refresh token through the real client.
class _TestRefresher implements ITokenRefresher {
  _TestRefresher(this._storage);

  final LocalStorage _storage;
  late RestClient client;

  @override
  Future<TokenPair> refresh() async {
    final rt = await _storage.read<String>(StorageKey.userRefreshToken);
    if (rt == null) throw UnauthorizedException();
    final response = await client.getDio().post<dynamic>(
      '/v1/auth/token/refresh',
      data: <String, dynamic>{'refresh_token': rt, 'user_type': 'customer'},
      options: Options(
        extra: const <String, dynamic>{kSignWithAppKeyExtra: true},
      ),
    );
    final body = response.data;
    final data = body is Map ? body['data'] : null;
    final access = data is Map ? data['access_token']?.toString() : null;
    if (access == null || access.isEmpty) throw UnauthorizedException();
    return TokenPair(
      accessToken: access,
      refreshToken: data is Map ? data['refresh_token']?.toString() : null,
      signingKey: SessionSigningKey.fromTokenPayload(data is Map ? data : null),
    );
  }
}

/// The real network stack (RestClient with its full interceptor chain, a real
/// in-memory Drift outbox, the real OutboxSyncWorker) wired to the stateful
/// mock backend. Nothing on the client side is mocked except the platform
/// (device info, connectivity, secure storage).
class ChaosHarness {
  ChaosHarness._();

  late MockServer server;
  late RestClient client;
  late LocalDatabase db;
  late OutboxSyncWorker worker;
  late OutboxMonitor monitor;
  late FakeStorage storage;
  late FakeConnectivity connectivity;
  late TokenCache tokenCache;
  late SessionRepository session;

  /// The app's status; a 426 from the API turns it to force update.
  final appStatus = AppStatusRepository();

  /// The device; tests change `versionName` to stand for an app update.
  late DeviceUtil device;

  Dio get dio => client.getDio();

  /// [database] and [storage] outlive the harness when they are on disk, as an
  /// app's do.
  static Future<ChaosHarness> start({
    ServerConfig config = const ServerConfig(),
    QueryExecutor? database,
    FakeStorage? storage,
    Uri? remoteServer,
  }) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // flutter_test replaces HttpClient with one that answers 400 to everything.
    HttpOverrides.global = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_udid'),
          (call) async => 'chaos-test-device-udid',
        );

    final h = ChaosHarness._();
    // A [remoteServer] belongs to the test that started this process.
    if (remoteServer == null) h.server = await MockServer.start(config: config);
    environment = _TestEnvironment(
      (remoteServer ?? h.server.baseUri).toString(),
      config.apiKey,
    );
    HmacInterceptor.resetServerOffset();

    h.storage = storage ?? FakeStorage();
    await di.reset();
    di.registerSingleton<LocalStorage>(h.storage);

    h.connectivity = FakeConnectivity();
    h.db = LocalDatabase.forTesting(database ?? NativeDatabase.memory());
    h.tokenCache = TokenCache();
    h.session = SessionRepository(h.tokenCache);

    final device = h.device = _MockDeviceUtil();
    when(() => device.deviceName).thenReturn('chaos-device');
    when(() => device.platform).thenReturn('test');
    when(() => device.versionName).thenReturn('1.0.0');
    when(() => device.osVersion).thenReturn('test-os');
    when(() => device.deviceId).thenReturn('chaos-device-id');
    final lang = _MockLanguageCubit();
    when(() => lang.state).thenReturn(Language.english);

    final refresher = _TestRefresher(h.storage);
    h.client = RestClient(h.connectivity)
      ..init(
        RestClientConfig(
          localStorage: h.storage,
          refresher: refresher,
          tokenCache: h.tokenCache,
          sessionRepository: h.session,
          deviceUtil: device,
          languageCubit: lang,
          pinningStore: _MockPinningStore(),
          outboxDao: h.db.outboxDao,
          apiCacheDao: h.db.apiCacheDao,
          appStatusRepository: h.appStatus,
          tokenRefreshLease: TokenRefreshLease(h.db),
        ),
      );
    refresher.client = h.client;

    h.worker = OutboxSyncWorker(h.db, h.client, h.connectivity);
    h.monitor = OutboxMonitor(h.db);
    return h;
  }

  /// Signs in as [email]. With [account], records it as the outbox account
  /// before the token is cached, as UserRepository's login does.
  Future<void> login([String email = 'alice@example.com', String? account]) async {
    final r = await dio.post<dynamic>(
      '/v1/auth/login',
      data: <String, dynamic>{'email': email, 'password': 'password123'},
    );
    final data =
        (r.data as Map<String, dynamic>)['data'] as Map<String, dynamic>;
    await storage.write(StorageKey.userAccessToken, data['access_token']);
    await storage.write(StorageKey.userRefreshToken, data['refresh_token']);
    await storage.write(StorageKey.userType, 'customer');
    if (account != null) await storage.write(StorageKey.outboxAccount, account);
    tokenCache.set(data['access_token'] as String);
    // As UserRepository does: keep the session's signing key, if any.
    final key = SessionSigningKey.fromTokenPayload(data);
    if (key != null) {
      await storage.write(StorageKey.sessionSigningKey, key.encode());
    }
    tokenCache.setSigningKey(key);
  }

  /// A money transfer exactly as an app repository would issue it.
  Future<Response<dynamic>> postTransfer({
    int amountMinor = 1000,
    String from = 'acc_alice_usd',
    String to = 'acc_bob_usd',
    Map<String, dynamic> extra = const <String, dynamic>{'offline_write': true},
  }) {
    return dio.post<dynamic>(
      '/v1/transfers',
      data: <String, dynamic>{
        'from_account_id': from,
        'to_account_id': to,
        'amount_minor': amountMinor,
      },
      options: Options(extra: Map<String, dynamic>.of(extra)),
    );
  }

  int get committedTransfers => server.ledger.txns.length;

  int balance(String accountId) =>
      server.ledger.accounts[accountId]!.balanceMinor;

  Future<List<OutboxItem>> outbox() => db.select(db.outboxItems).get();

  Future<void> dispose() async {
    worker.dispose();
    await db.close();
    await server.close();
    await di.reset();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_udid'), null);
  }
}
