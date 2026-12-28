import 'package:core_network/rest_client.dart' show RestClient;
import 'package:dio/dio.dart';

/// Base class for all application interceptors.
///
/// ## Priority constants
/// These constants document the *intended* ordering of interceptors as they are
/// added to the [Dio] interceptor list in [RestClient._buildApiDio].
/// Dio does NOT have a priority-based scheduling system — interceptors run in
/// insertion order. These numbers serve as documentation and sanity-check aids,
/// not as runtime enforcement.
///
/// Intended order (lowest number = added first = runs first on request):
///   RetryInterceptor       (1)  — outermost: wraps all others for retries
///   HeaderInterceptor      (10) — attaches auth token + device headers
///   HmacInterceptor        (20) — signs the request (needs headers set first)
///   RefreshTokenInterceptor(40) — handles 401 token refresh on response
///   Logging                (30) — logs before/after network I/O
abstract class BaseInterceptor extends InterceptorsWrapper {
  static const int retryInterceptorPriority = 1;
  static const int headerInterceptorPriority = 10;
  static const int unauthorizedHeaderInterceptorPriority = 11;
  static const int cookieInterceptorPriority = 20;
  static const int logInterceptorPriority = 30;
  static const int curlInterceptorPriority = 31;
  static const int refreshInterceptorPriority = 40;
  static const int transformInterceptorPriority = 50;
}
