import 'dart:async';

import 'package:core_network/interceptor/session_guard.dart';
import 'package:dio/dio.dart';

/// Interceptor that deduplicates concurrent identical GET requests.
///
/// If multiple parts of the app trigger the same GET request at the same time,
/// only the first one goes to the network. Subsequent identical requests wait
/// for the first one to complete and share its result.
///
/// This prevents redundant network traffic and reduces server load.
///
/// **Failure semantics.** Followers share the leader's *successful* response
/// only. When the leader errors, followers do NOT inherit that error: an error
/// seen here is often intermediate — later interceptors (token refresh on 401,
/// [RetryInterceptor] on 502/503) may still recover the leader — so failing the
/// followers with it would surface a spurious error to every widget that asked
/// for the same data at the same moment. Instead each follower re-issues its own
/// request (flagged so it is not deduplicated again) and lets the normal
/// recovery machinery handle it.
///
/// **Interceptors after this one** must let it see how the leader ended:
/// one that ends a request in `onRequest` has to call
/// `handler.reject(err, true)` or `handler.resolve(response, true)`. Dio's
/// defaults skip every following `onError`/`onResponse`, so this interceptor
/// never learnt the leader was done, and every identical GET after it waited
/// [followerTimeout] for nothing. As a safety net, a follower that times out
/// now sends its own request instead of failing.
class DedupInterceptor extends Interceptor {
  DedupInterceptor({this.followerTimeout = const Duration(seconds: 60)});

  /// How long a follower waits for the leader before sending its own
  /// request.
  final Duration followerTimeout;

  static const String _followerFlag = 'dedup_follower';

  /// Completes with the leader's response, or with `null` when the leader
  /// failed and followers must fend for themselves.
  final _inFlight = <String, Completer<Response<dynamic>?>>{};

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    // Only deduplicate GET requests. POST/PUT/DELETE may have side effects
    // and should not be deduplicated unless specifically designed for it.
    if (options.method != 'GET' ||
        options.cancelToken != null ||
        options.extra[_followerFlag] == true) {
      return handler.next(options);
    }

    final key = _buildKey(options);

    final leader = _inFlight[key];
    if (leader != null) {
      try {
        final response = await leader.future.timeout(
          followerTimeout,
          onTimeout: () {
            // The leader never reported back (see the class doc). Forget it
            // — unless a newer leader has already taken its place — and let
            // this request go out on its own.
            if (identical(_inFlight[key], leader)) _inFlight.remove(key);
            return null;
          },
        );
        if (response == null) {
          // Leader failed or never reported back. Run independently.
          options.extra[_followerFlag] = true;
          return handler.next(options);
        }
        // Return a copy of the response to ensure it has the current request's
        // RequestOptions. This is important for logging and correct tracing.
        return handler.resolve(_copyResponse(response, options));
      } on DioException catch (e) {
        return handler.reject(e);
      } on Exception catch (e) {
        return handler.reject(
          DioException(
            requestOptions: options,
            error: e,
          ),
        );
      }
    }

    final completer = Completer<Response<dynamic>?>();
    _inFlight[key] = completer;

    // Failsafe: ensure we clean up if something goes wrong.
    // Dio usually triggers onResponse or onError, but this is an extra layer
    // of protection against memory leaks.
    unawaited(
      completer.future.whenComplete(() {
        if (_inFlight[key] == completer) {
          _inFlight.remove(key);
        }
      }),
    );

    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    if (response.requestOptions.method == 'GET' &&
        response.requestOptions.extra[_followerFlag] != true) {
      final key = _buildKey(response.requestOptions);
      _inFlight.remove(key)?.complete(response);
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (err.requestOptions.method == 'GET' &&
        err.requestOptions.extra[_followerFlag] != true) {
      final key = _buildKey(err.requestOptions);
      // Signal followers to run on their own instead of inheriting the error.
      _inFlight.remove(key)?.complete(null);
    }
    handler.next(err);
  }

  // The session is part of the key: a request of the user who just signed in
  // must not be answered with the response the previous user is waiting for.
  String _buildKey(RequestOptions options) =>
      '${options.extra[SessionGuard.epochExtra]}_${options.method}_${options.uri}_${options.queryParameters}';

  Response<dynamic> _copyResponse(
    Response<dynamic> response,
    RequestOptions options,
  ) {
    return Response(
      data: response.data,
      headers: response.headers,
      requestOptions: options,
      isRedirect: response.isRedirect,
      statusCode: response.statusCode,
      statusMessage: response.statusMessage,
      redirects: response.redirects,
      extra: response.extra,
    );
  }
}
