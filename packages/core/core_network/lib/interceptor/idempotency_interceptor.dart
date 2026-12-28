import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

/// Interceptor that adds an 'X-Idempotency-Key' to POST and PUT requests.
///
/// This ensures that if a request is retried due to network issues, the
/// backend can identify it as the same operation and avoid duplicate
/// processing (e.g., charging a user twice).
///
/// The key is stored in [RequestOptions.extra] so that the same key is
/// reused across retries of the same logical request.
class IdempotencyInterceptor extends Interceptor {
  static const _headerName = 'X-Idempotency-Key';
  static const _extraKey = 'idempotency_key';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    // Only apply to state-changing methods that are not naturally idempotent.
    if (options.method == 'POST' ||
        options.method == 'PUT' ||
        options.method == 'PATCH') {
      // Reuse existing key from retries, or generate a new one.
      final existingKey = options.extra[_extraKey] as String?;
      final key = existingKey ?? const Uuid().v4();

      options.extra[_extraKey] = key;
      options.headers[_headerName] = key;
    }

    handler.next(options);
  }
}
