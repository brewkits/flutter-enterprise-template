import 'package:core_network_api/model/api_error.dart';
import 'package:core_network_api/model/api_response.dart';

/// How a backend wraps its response bodies.
///
/// [BaseRemoteDataSource] reads every body through one of these, so an app
/// whose backend uses another shape (no wrapper at all, or `{result: ...}`)
/// sets its own instead of editing the base:
///
/// ```dart
/// BaseRemoteDataSource.defaultEnvelope = const PlainEnvelope();
/// ```
///
/// or passes `AppExtensions(responseEnvelope: const PlainEnvelope())`.
abstract class ResponseEnvelope {
  const ResponseEnvelope();

  /// The payload of a successful (2xx) response. [body] is the decoded JSON:
  /// a map, a list or null.
  Object? dataOf(Object? body);

  /// The error a failed response carries in its [body], or null when the
  /// body says nothing usable (the HTTP status then decides the code).
  ApiError? errorOf(Object? body);
}

/// The base's original shape: `{"data": ..., "error": {"code", "message"}}`.
///
/// A body that is not in this shape (a plain object, or a list at the root)
/// is returned as it is rather than read as "no data".
class DataErrorEnvelope extends ResponseEnvelope {
  const DataErrorEnvelope();

  @override
  Object? dataOf(Object? body) {
    if (ApiResponse.valid(body)) {
      return ApiResponse.fromJson(body! as Map<String, dynamic>).data;
    }
    return body;
  }

  @override
  ApiError? errorOf(Object? body) {
    if (!ApiResponse.valid(body)) return null;
    return ApiResponse.fromJson(body! as Map<String, dynamic>).error;
  }
}

/// A backend with no wrapper: the body is the data. A failed response may
/// carry `{"code": ..., "message": ...}` at the root, or under `"error"`.
class PlainEnvelope extends ResponseEnvelope {
  const PlainEnvelope();

  @override
  Object? dataOf(Object? body) => body;

  @override
  ApiError? errorOf(Object? body) {
    if (body is! Map<String, dynamic>) return null;
    final nested = body['error'];
    final source = nested is Map<String, dynamic> ? nested : body;
    if (source['code'] is! String && source['message'] is! String) return null;
    return ApiError.fromJson(source);
  }
}
