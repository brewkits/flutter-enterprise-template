import 'dart:collection' show LinkedHashMap;
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:core_domain/config/core_global.dart';
import 'package:core_domain/config/environment.dart';
import 'package:core_domain/domain/session_signing_key.dart';
import 'package:core_domain/services/i_performance_service.dart';
import 'package:core_domain/storage/storage_key.dart';
import 'package:core_global_states/language_cubit.dart';
import 'package:core_global_states/session_repository.dart';
import 'package:core_global_states/token_cache.dart';
import 'package:core_network/app_status_repository.dart';
import 'package:core_network/interceptor/circuit_breaker_interceptor.dart';
import 'package:core_network/interceptor/connectivity_interceptor.dart';
import 'package:core_network/interceptor/dedup_interceptor.dart';
import 'package:core_network/interceptor/dio_2_curl_interceptor.dart';
import 'package:core_network/interceptor/header_interceptor.dart';
import 'package:core_network/interceptor/hmac_interceptor.dart';
import 'package:core_network/interceptor/idempotency_interceptor.dart';
import 'package:core_network/interceptor/mock_interceptor.dart';
import 'package:core_network/interceptor/offline_cache_interceptor.dart';
import 'package:core_network/interceptor/offline_write_interceptor.dart';
import 'package:core_network/interceptor/outbox_purpose_guard.dart';
import 'package:core_network/interceptor/refresh_token_interceptor.dart';
import 'package:core_network/interceptor/retry_interceptor.dart';
import 'package:core_network/interceptor/session_guard.dart';
import 'package:core_network/interceptor/upgrade_required_interceptor.dart';
import 'package:core_network/outbox_account.dart';
import 'package:core_network/pinned_http_client_adapter.dart';
import 'package:core_network/pinning_store.dart';
import 'package:core_network/ssl_config.dart';
import 'package:core_network/token_refresh_lease.dart';
import 'package:core_network_api/i_rest_client.dart';
import 'package:core_network_api/i_token_refresher.dart';
import 'package:core_storage/database/daos/api_cache_dao.dart';
import 'package:core_storage/database/daos/outbox_dao.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:core_utils/device_util.dart';
import 'package:core_utils/logger/sanitized_logger.dart';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';

/// Groups the async DI dependencies [RestClient.init] needs, resolved after
/// `allReady()`. See [RestClient.init] for why this two-phase init exists.
class RestClientConfig {
  const RestClientConfig({
    required this.localStorage,
    required this.refresher,
    required this.tokenCache,
    required this.sessionRepository,
    required this.deviceUtil,
    required this.languageCubit,
    required this.pinningStore,
    required this.outboxDao,
    required this.apiCacheDao,
    this.performanceService,
    this.outboxAccount,
    this.appStatusRepository,
    this.tokenRefreshLease,
  });

  final LocalStorage localStorage;
  final ITokenRefresher refresher;
  final TokenCache tokenCache;
  final SessionRepository sessionRepository;
  final DeviceUtil deviceUtil;
  final LanguageCubit languageCubit;
  final PinningStore pinningStore;
  final OutboxDao outboxDao;
  final ApiCacheDao apiCacheDao;
  final IPerformanceService? performanceService;

  /// Stamps queued writes with the signed-in account (see [OutboxAccount]).
  /// Defaults to one built from [localStorage] and [tokenCache].
  final OutboxAccount? outboxAccount;

  /// When given, a `426 Upgrade Required` from the API shows the update
  /// screen (`UpgradeRequiredInterceptor`).
  final AppStatusRepository? appStatusRepository;

  /// Keeps the app and the background sync from refreshing the token at the
  /// same time.
  final TokenRefreshLease? tokenRefreshLease;
}

/// HTTP client wrapper built on Dio.
///
/// [RestClient] is registered as a **singleton** in the DI container.
/// The [_defaultDio], [_uploadDio], and [_downloadDio] instances are created
/// once in the constructor and reused for all requests. This ensures:
///   1. [RefreshTokenInterceptor] retains its queue state across concurrent requests.
///   2. No redundant object allocation per request.
///
/// Custom-URL requests (via [getDio] with a [customUrl]) still create a fresh
/// Dio instance because they target external hosts that do not share tokens.
@LazySingleton(as: IRestClient)
class RestClient implements IRestClient {
  RestClient(this._connectivity);
  final Connectivity _connectivity;
  static const int _defaultTimeout = 30; // seconds
  static const int _downloadConnectTimeout = 15;
  static const int _downloadReceiveTimeout = 90;

  late final Dio _defaultDio;
  late final Dio _uploadDio;
  late final Dio _downloadDio;

  /// Shared interceptors — created once so state (e.g. token-refresh queue) persists.
  late final RefreshTokenInterceptor _refreshTokenInterceptor;
  late final OfflineWriteInterceptor _offlineWriteInterceptor;
  late final HeaderInterceptor _headerInterceptor;
  late final PinningStore _pinningStore;
  late final OutboxDao _outboxDao;
  late final ApiCacheDao _apiCacheDao;
  IPerformanceService? _performanceService;
  late final TokenCache _tokenCache;
  late final LocalStorage _localStorage;
  late final OutboxAccount _outboxAccount;
  AppStatusRepository? _appStatusRepository;

  bool _isInitialized = false;

  /// Maximum number of custom-host Dio instances kept alive simultaneously.
  ///
  /// In practice, apps hit a small, fixed set of external hosts (one S3 bucket,
  /// one image CDN, …). A cap of 10 is generous. If the app somehow generates
  /// more unique hosts, the oldest entry is evicted before adding the new one,
  /// preventing unbounded memory growth from dynamic URLs.
  static const int _kMaxCustomDioInstances = 10;

  /// LRU cache of Dio instances keyed by base URL.
  ///
  /// [LinkedHashMap] preserves insertion order, which lets us evict the
  /// least-recently-inserted entry in O(1) when the cap is reached.
  final Map<String, ({Dio dio, DateTime lastUsed})> _customDioCache = {};

  void _requireInitialized(String caller) {
    if (!_isInitialized) {
      throw StateError(
        '$caller called before RestClient.init(). '
        'Ensure setupDI() calls restClient.init(...) after allReady().',
      );
    }
  }

  /// Returns the [Dio] instance for standard API calls.
  ///
  /// If [customUrl] is provided a **cached** Dio instance for that host is
  /// returned (or created on first use). Custom instances have no auth
  /// interceptors and no SSL pinning — they target external hosts whose
  /// certificates differ from the API's pinned cert (e.g. pre-signed S3 URLs).
  ///
  /// Set [isUpload] to `true` to use the upload-configured instance.
  @override
  Dio getDio({String? customUrl, bool isUpload = false}) {
    _requireInitialized('getDio()');
    if (customUrl != null) {
      final now = DateTime.now();

      // TTL eviction (5 minutes)
      final expiredKeys = _customDioCache.entries
          .where((e) => now.difference(e.value.lastUsed).inMinutes >= 5)
          .map((e) => e.key)
          .toList();
      for (final key in expiredKeys) {
        _customDioCache.remove(key)?.dio.close();
      }

      // Re-use cached instance when available (O(1) lookup).
      final cached = _customDioCache[customUrl];
      if (cached != null) {
        // Update LRU by re-inserting at the end
        _customDioCache.remove(customUrl);
        _customDioCache[customUrl] = (dio: cached.dio, lastUsed: now);
        return cached.dio;
      }

      // Evict the oldest entry when at capacity (O(1) via insertion-order map).
      // Close the evicted Dio instance so its connection pool is released.
      if (_customDioCache.length >= _kMaxCustomDioInstances) {
        final oldestKey = _customDioCache.keys.first;
        // ! is safe: oldestKey came from keys.first, so the entry is present.
        _customDioCache.remove(oldestKey)!.dio.close();
      }

      // Standard TLS validation — no pinning, no cert bypass.
      // External hosts (S3, CDNs) use their own certificates which are
      // not in SslConfig.allowedFingerprints.
      final dio = Dio(
        BaseOptions(
          baseUrl: customUrl,
          connectTimeout: const Duration(seconds: _defaultTimeout),
          receiveTimeout: const Duration(seconds: _defaultTimeout),
          extra: {'custom_url': customUrl},
        ),
      );
      dio.transformer = BackgroundTransformer();
      _applyLogging(dio);
      _customDioCache[customUrl] = (dio: dio, lastUsed: now);
      return dio;
    }
    return isUpload ? _uploadDio : _defaultDio;
  }

  /// Finalizes setup after all async DI deps are resolved.
  ///
  /// Must be called once in `setupDI()` after `allReady()`. The `@preResolve`
  /// deps (LocalStorage, DeviceUtil) are guaranteed ready at that point.
  /// Calling any `getDio*` method before `init()` throws a [StateError].
  ///
  /// This explicit two-phase init exists because injectable's code generator
  /// does not currently support constructor injection for classes whose deps
  /// mix sync and `@preResolve`-async registrations in the same container.
  void init(RestClientConfig config) {
    _performanceService = config.performanceService;
    _tokenCache = config.tokenCache;
    _localStorage = config.localStorage;
    _pinningStore = config.pinningStore;
    _outboxDao = config.outboxDao;
    _apiCacheDao = config.apiCacheDao;
    _appStatusRepository = config.appStatusRepository;
    _outboxAccount =
        config.outboxAccount ??
        OutboxAccount(config.localStorage, config.tokenCache);
    // Every way a session ends — logout, a refresh token the server
    // rejected, a SessionExpiredEffect — leaves no token, user or cached
    // response of that account on the device. Queued writes stay: they carry
    // their account and wait for it to sign in again.
    config.sessionRepository.onSessionEnd(() async {
      await config.localStorage.clearSession();
      await config.apiCacheDao.clearAll();
    });
    _offlineWriteInterceptor = OfflineWriteInterceptor(
      outboxDao: _outboxDao,
      connectivity: _connectivity,
      account: _outboxAccount,
    );
    _refreshTokenInterceptor = RefreshTokenInterceptor(
      keepWrite: _offlineWriteInterceptor.keep,
      localStorage: config.localStorage,
      restClient: this,
      refresher: config.refresher,
      tokenCache: config.tokenCache,
      sessionRepository: config.sessionRepository,
      apiCacheDao: config.apiCacheDao,
      lease: config.tokenRefreshLease,
    );
    _headerInterceptor = HeaderInterceptor(
      deviceUtil: config.deviceUtil,
      tokenCache: config.tokenCache,
      languageCubit: config.languageCubit,
      localStorage: config.localStorage,
    );
    _defaultDio = _buildApiDio(isUpload: false);
    _uploadDio = _buildApiDio(isUpload: true);
    _downloadDio = _buildDownloadDio();
    _isInitialized = true;
  }

  /// Returns the [Dio] instance configured for file downloads from external URLs.
  ///
  /// This instance has no auth interceptors and no SSL pinning — downloads
  /// typically target pre-signed CDN / S3 URLs that carry credentials in query
  /// parameters and use certificates unrelated to the API's pinned cert.
  @override
  Dio getDioForDownload() {
    _requireInitialized('getDioForDownload()');
    return _downloadDio;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Private builders
  // ─────────────────────────────────────────────────────────────────────────

  Dio _buildApiDio({required bool isUpload}) {
    // Use `late final` so the closure passed to RetryInterceptor can reference
    // `dio` before the variable is assigned — by the time any retry fires, the
    // Dio instance is fully constructed and stored in `dio`.
    late final Dio dio;
    final retryInterceptor = RetryInterceptor(dioFactory: () => dio);

    dio = Dio(
      BaseOptions(
        baseUrl: environment.apiUrl,
        connectTimeout: const Duration(seconds: _defaultTimeout),
        receiveTimeout: const Duration(seconds: _defaultTimeout),
        extra: {'is_upload': isUpload},
      ),
    );
    _setupSecurity(dio);

    // Error handlers run in this same order, so for a request that opted
    // into the offline cache or the outbox, a network error is answered from
    // the cache or queued BEFORE RetryInterceptor sees it. That is on
    // purpose: the user gets the cached data or a "queued" result at once
    // instead of waiting through up to three backed-off retries (~14 s), and
    // the outbox retries queued writes itself. Requests that opted into
    // neither are retried as usual.
    //
    // The offline cache must run BEFORE the connectivity check. The
    // connectivity check rejects offline requests, and a rejected request
    // skips every later interceptor, so a cache placed after it was never
    // consulted offline and users saw an error after a 2 s wait instead of
    // their cached data.
    // First of all: every other interceptor may ask which session a request
    // belongs to.
    dio.interceptors.add(SessionGuard(_tokenCache));
    // Before the outbox and the offline cache, which resolve errors and would
    // hide a 426 from it.
    final appStatus = _appStatusRepository;
    if (appStatus != null) dio.interceptors.add(UpgradeRequiredInterceptor(appStatus));
    if (!isUpload) {
      dio.interceptors.add(
        OfflineCacheInterceptor(
          apiCacheDao: _apiCacheDao,
          connectivity: _connectivity,
          tokenCache: _tokenCache,
        ),
      );
    }
    dio.interceptors.add(ConnectivityInterceptor(connectivity: _connectivity));
    if (!isUpload) {
      dio.interceptors.add(
        _offlineWriteInterceptor,
      );
      dio.interceptors.add(DedupInterceptor());
    }
    dio.interceptors.add(IdempotencyInterceptor());

    dio.interceptors
      // Before Header and Hmac: a token about to expire is refreshed first,
      // so the request carries the new token and the new session key's
      // signature. Shares the refresh queue with _refreshTokenInterceptor.
      ..add(_refreshTokenInterceptor.proactiveRefresh)
      ..add(_headerInterceptor) // Shared instance — constructor-injected deps
      ..add(
        HmacInterceptor(
          dioFactory: () => dio,
          performanceService: _performanceService,
          tokenCache: _tokenCache,
          signingKeyLoader: () async => SessionSigningKey.decode(
            await _localStorage.read<String>(StorageKey.sessionSigningKey),
          ),
        ),
      )
      // Last before the request leaves, after every wait above.
      ..add(OutboxPurposeGuard(_outboxDao, _outboxAccount))
      ..add(retryInterceptor)
      ..add(CircuitBreakerInterceptor())
      ..add(
        _refreshTokenInterceptor,
      ); // Shared instance — preserves queue state
    _applyLogging(dio);
    return dio;
  }

  Dio _buildDownloadDio() {
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: _downloadConnectTimeout),
        receiveTimeout: const Duration(seconds: _downloadReceiveTimeout),
        sendTimeout: const Duration(seconds: _downloadConnectTimeout),
        responseType: ResponseType.bytes,
      ),
    );
    // NO SSL pinning: downloads target external CDN / S3 hosts whose
    // certificates are not in SslConfig.allowedFingerprints. Standard TLS
    // validation (the Dart VM default) applies — no cert bypass either.
    _applyLogging(dio, logBody: false);
    return dio;
  }

  /// Configures security headers and certificate validation.
  ///
  /// - Non-production: Trusts all certificates to allow proxying/debugging.
  /// - Production: Enforces strict SSL Pinning via [SslConfig.allowedFingerprints].
  ///
  /// ⚠️ Before releasing to production, populate [SslConfig.allowedFingerprints]
  /// with real SHA-256 fingerprints. See `ssl_config.dart` for instructions.
  void _setupSecurity(Dio dio) {
    if (environment.flavor == Flavor.dev || environment.flavor == Flavor.qc) {
      // dev & qc: allow self-signed / proxy certs so devs and testers can
      // inspect traffic with Charles or mitmproxy.
      // ⚠️  Do NOT extend this to staging/production — those environments may
      // process real user data and are vulnerable to MITM attacks if cert-checking
      // is disabled.
      //
      // Defence in depth: the flavor alone is a runtime string that a bad
      // config could flip. Outside debug builds the bypass additionally needs
      // an explicit compile-time opt-in (--dart-define=ALLOW_INSECURE_TLS=true,
      // e.g. for a QC release APK that testers proxy through Charles), so a
      // release build never disables certificate checking by accident.
      const allowInsecureTls = bool.fromEnvironment('ALLOW_INSECURE_TLS');
      if (kDebugMode || allowInsecureTls) {
        dio.httpClientAdapter = IOHttpClientAdapter(
          createHttpClient: () =>
              HttpClient()..badCertificateCallback = (_, __, ___) => true,
        );
      }
      return;
    }

    if (environment.flavor != Flavor.production) {
      // staging / demo: standard TLS validation — no cert pinning,
      // but also no cert bypass.
      return;
    }

    // Production: Strict SHA-256 certificate pinning.
    if (!SslConfig.isConfigured &&
        _pinningStore.effectiveFingerprints.isEmpty) {
      // Fail fast and loudly during development — never silently pass.
      throw StateError(
        '[RestClient] SSL Pinning is not configured for production. '
        'Add real SHA-256 fingerprints to SslConfig.allowedFingerprints '
        'in packages/core/core_network/lib/ssl_config.dart',
      );
    }

    // Checked during the TLS handshake, before anything is sent — see
    // PinnedHttpClientAdapter for why validateCertificate is not enough.
    dio.httpClientAdapter = PinnedHttpClientAdapter(
      fingerprints: () => _pinningStore.effectiveFingerprints,
    );
  }

  /// Adds logging and mock interceptors. Logging is restricted to debug builds.
  void _applyLogging(Dio dio, {bool logBody = true}) {
    // MockInterceptor is demo-only in standard project, but enabled for dev
    // here to allow running the demo flow without a real backend.
    if (environment.flavor == Flavor.demo || environment.flavor == Flavor.dev) {
      dio.interceptors.add(MockInterceptor());
    }

    if (kDebugMode) {
      dio.interceptors
        ..add(Dio2CurlInterceptor())
        ..add(
          PrettyDioLogger(
            requestHeader: true,
            requestBody: logBody,
            responseBody: logBody,
            responseHeader: !logBody,
            // PrettyDioLogger prints one line per call; the line printer
            // keeps the state needed to redact multi-line sensitive values.
            logPrint: SanitizingLinePrinter().call,
          ),
        );
    }
  }
}
