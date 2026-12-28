import 'package:core_global_states/token_cache.dart';
import 'package:core_network/api_constants.dart';
import 'package:dio/dio.dart';

/// The session a request was made in has ended and the request was not sent
/// (again) for whoever is signed in now.
///
/// It reaches callers as a cancelled request (`ApiCode.requestCancelled`),
/// never as a 401: a 401 would end the session of the next user.
class SessionChangedException implements Exception {
  const SessionChangedException();

  @override
  String toString() => 'SessionChangedException: the session of this request has ended';
}

/// Ties every API request to the session it was made in.
///
/// A request can outlive its session: it waits for a retry, a token refresh
/// or the outbox while one user logs out and the next signs in. Every place
/// that attaches a token, shares a response or stores one compares the
/// request's session with the current one, so nothing of the first user is
/// sent, shown or stored for the second.
///
/// The interceptor itself only stamps the request and must run first.
/// `HeaderInterceptor` refuses a stale request before attaching a token.
class SessionGuard extends Interceptor {
  SessionGuard(this._tokenCache);

  final TokenCache _tokenCache;

  /// `RequestOptions.extra` key: `TokenCache.sessionEpoch` when the request
  /// was first made. Kept across retries, which reuse the same options.
  static const epochExtra = 'session_epoch';

  /// `RequestOptions.extra` key: the `OutboxAccount` a request must be sent
  /// for. Compared with the account in storage, so it also holds when another
  /// isolate changed the session.
  static const accountExtra = 'session_account';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra.putIfAbsent(epochExtra, () => _tokenCache.sessionEpoch);
    handler.next(options);
  }

  /// Whether the session [options] was made in has ended. False for a request
  /// without a stamp, and for login, refresh and logout, which are about a
  /// session rather than in one (the server is told about a logout after the
  /// session has ended on the device).
  static bool isStale(RequestOptions options, TokenCache? tokenCache) {
    final epoch = options.extra[epochExtra];
    if (epoch == null || tokenCache == null) return false;
    if (ApiConstants.pathsToIgnoreCheckRefreshToken.any(options.path.contains)) {
      return false;
    }
    return epoch != tokenCache.sessionEpoch;
  }

  static DioException error(RequestOptions options) => DioException(
    requestOptions: options,
    type: DioExceptionType.cancel,
    error: const SessionChangedException(),
    message: 'The session of this request has ended.',
  );
}
