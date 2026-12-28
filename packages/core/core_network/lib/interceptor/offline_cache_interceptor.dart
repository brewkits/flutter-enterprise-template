import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:core_global_states/token_cache.dart';
import 'package:core_network/interceptor/session_guard.dart';
import 'package:core_network_api/base_remote_data_source.dart' show kOfflineCacheExtra;
import 'package:core_storage/database/daos/api_cache_dao.dart';
import 'package:core_utils/log_util.dart';
import 'package:dio/dio.dart';

/// Interceptor that transparently caches GET requests for offline reads.
///
/// On successful GET responses (HTTP 200), the response body is encoded to JSON
/// and stored via [ApiCacheDao] — the same encrypted Drift/SQLCipher database
/// used by the Outbox, so the app has a single local-persistence stack instead
/// of mixing Hive and Drift.
///
/// When the device is offline, or when a request fails due to transient network
/// errors (timeouts, connection issues), the cached response is returned instead
/// of propagating the error to the UI. Cached responses carry
/// [fromCacheKey] in [Response.extra].
///
/// Must be added to the Dio interceptor list BEFORE `ConnectivityInterceptor`:
/// that interceptor rejects offline requests, and a rejected request never
/// reaches later interceptors.
class OfflineCacheInterceptor extends Interceptor {
  OfflineCacheInterceptor({
    required ApiCacheDao apiCacheDao,
    Connectivity? connectivity,
    TokenCache? tokenCache,
  }) : _apiCacheDao = apiCacheDao,
       _tokenCache = tokenCache,
       _connectivity = connectivity ?? Connectivity();

  final ApiCacheDao _apiCacheDao;
  final Connectivity _connectivity;

  /// When given, a response that arrives after its session ended is not
  /// stored: the cache was already cleared for the next user.
  final TokenCache? _tokenCache;

  /// A cached entry older than this is treated as a cache miss (and
  /// opportunistically evicted) rather than served indefinitely. Also used
  /// as the cutoff for the startup housekeeping sweep — see
  /// `_cleanUpExpiredApiCache` in app_bootstrap.dart.
  static const Duration maxCacheAge = Duration(days: 7);

  /// Caches every GET, as the base did before caching became opt-in. Off by
  /// default: a response reaches the disk only when its request carries
  /// [kOfflineCacheExtra] (`get(..., cacheOffline: true)`), so a screen with
  /// personal data is not stored by accident.
  static bool cacheAllGets = false;

  /// Whether [options] may be stored and served offline: a GET that opted in
  /// (or [cacheAllGets]) and did not opt out with `no-cache`.
  static bool shouldCache(RequestOptions options) =>
      options.method.toUpperCase() == 'GET' &&
      options.extra['no-cache'] != true &&
      (cacheAllGets || options.extra[kOfflineCacheExtra] == true);

  /// Set to `true` in [Response.extra] when a response was served from the
  /// offline cache, so callers can show a "showing saved data" hint.
  static const String fromCacheKey = 'from_cache';

  String buildCacheKey(RequestOptions options) {
    final sortedKeys = options.queryParameters.keys.toList()..sort();
    final sortedParams = {
      for (final k in sortedKeys) k: options.queryParameters[k],
    };
    return '${options.method}_${options.uri.host}:${options.uri.port}${options.uri.path}_$sortedParams';
  }

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!shouldCache(options)) return handler.next(options);

    var isOffline = options.extra['_is_offline'] as bool?;
    if (isOffline == null) {
      final connectivityResult = await _connectivity.checkConnectivity();
      isOffline = connectivityResult.contains(ConnectivityResult.none) ||
          connectivityResult.isEmpty;
    }

    if (isOffline) {
      final key = buildCacheKey(options);
      final cachedJson = await _apiCacheDao.get(key, maxAge: maxCacheAge);
      if (cachedJson != null) {
        Log.d('OfflineCacheInterceptor: Offline cache HIT for key=$key');
        try {
          final decodedData = jsonDecode(cachedJson);
          final response = Response<dynamic>(
            requestOptions: options,
            data: decodedData,
            statusCode: 200,
            statusMessage: 'Offline Cache Hit',
            extra: {fromCacheKey: true},
          );
          return handler.resolve(response);
        } on Exception catch (e) {
          Log.w(
            'OfflineCacheInterceptor: Failed to decode cached JSON',
            error: e,
          );
        }
      } else {
        Log.d('OfflineCacheInterceptor: Offline cache MISS for key=$key');
      }
    }

    handler.next(options);
  }

  @override
  Future<void> onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) async {
    // Only cache successful GET requests that do not opt out of caching.
    if (shouldCache(response.requestOptions) &&
        response.statusCode == 200 &&
        response.data != null) {
      final key = buildCacheKey(response.requestOptions);
      try {
        final encoded = jsonEncode(response.data);
        if (SessionGuard.isStale(response.requestOptions, _tokenCache)) {
          return handler.next(response);
        }
        await _apiCacheDao.put(key, encoded);
        Log.d('OfflineCacheInterceptor: Cached response for key=$key');
      } on Exception catch (e) {
        Log.w(
          'OfflineCacheInterceptor: Failed to encode response data',
          error: e,
        );
      }
    }
    handler.next(response);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    if (shouldCache(err.requestOptions) && !SessionGuard.isStale(err.requestOptions, _tokenCache)) {
      final isNetworkError =
          err.type == DioExceptionType.connectionError ||
          err.type == DioExceptionType.connectionTimeout ||
          err.type == DioExceptionType.receiveTimeout ||
          err.type == DioExceptionType.sendTimeout;

      if (isNetworkError) {
        final key = buildCacheKey(err.requestOptions);
        final cachedJson = await _apiCacheDao.get(key, maxAge: maxCacheAge);
        if (cachedJson != null) {
          Log.d(
            'OfflineCacheInterceptor: Transient network error. '
            'Falling back to cache for key=$key',
          );
          try {
            final decodedData = jsonDecode(cachedJson);
            final response = Response<dynamic>(
              requestOptions: err.requestOptions,
              data: decodedData,
              statusCode: 200,
              statusMessage: 'Offline Cache Hit (Network Fallback)',
              extra: {fromCacheKey: true},
            );
            return handler.resolve(response);
          } on Exception catch (e) {
            Log.w(
              'OfflineCacheInterceptor: Failed to decode cached JSON '
              'on error fallback',
              error: e,
            );
          }
        }
      }
    }
    handler.next(err);
  }
}
