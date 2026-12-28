import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:core_error/no_connectivity_exception.dart';
import 'package:core_network/interceptor/base_interceptor.dart';
import 'package:core_utils/log_util.dart';
import 'package:dio/dio.dart';

/// Interceptor that checks network connectivity before each request.
///
/// If the device is offline, it throws a [NoConnectivityException] immediately
/// instead of waiting for the default timeout. This gives the UI a fast,
/// predictable signal to show an offline banner or toast.
///
/// Pattern adapted from KMP Base's `ConnectivityPlugin`.
class ConnectivityInterceptor extends BaseInterceptor {
  ConnectivityInterceptor({Connectivity? connectivity})
    : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final connectivityResult = await _connectivity.checkConnectivity();
    final isOffline =
        connectivityResult.contains(ConnectivityResult.none) ||
        connectivityResult.isEmpty;
    options.extra['_is_offline'] = isOffline;

    if (isOffline) {
      // Writes that opted into the offline outbox must NOT be rejected here.
      // Dio skips the remaining interceptors' onError when a request
      // interceptor rejects, so OfflineWriteInterceptor (which sits after this
      // one) would never get the chance to queue the request and the user's
      // action would be lost with an error instead of being saved for later.
      if (options.extra['offline_write'] == true &&
          options.method.toUpperCase() != 'GET') {
        return super.onRequest(options, handler);
      }

      // 🛡️ TRANSIENT NETWORK HANDOFF: Wait 2000ms before failing.
      // We ONLY do this for GET requests. For time-sensitive mutations (POST/PUT),
      // we fail fast to let the UI react instantly rather than causing a 2000ms stutter.
      if (options.method.toUpperCase() == 'GET') {
        Log.d(
          'ConnectivityInterceptor: Offline detected for GET request, waiting 2000ms...',
        );
        await Future.delayed(const Duration(milliseconds: 2000));
        final retryResult = await _connectivity.checkConnectivity();
        if (!retryResult.contains(ConnectivityResult.none) &&
            retryResult.isNotEmpty) {
          Log.d('ConnectivityInterceptor: Network recovered, proceeding.');
          options.extra['_is_offline'] = false;
          return super.onRequest(options, handler);
        }
      }

      Log.w(
        'ConnectivityInterceptor: No internet connection, aborting request.',
      );
      handler.reject(
        DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
          error: const NoConnectivityException(),
        ),
      );
      return;
    }

    options.extra['_is_offline'] = false;
    super.onRequest(options, handler);
  }
}
