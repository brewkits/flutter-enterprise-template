import 'package:core_domain/constants/enum/api_code.dart';
import 'package:equatable/equatable.dart';

/// Domain-level failure taxonomy.
///
/// Every repository returns [Result<T>] with [AppFailure] on the Left side.
/// Cubits pattern-match on variants — the analyzer catches missing cases.
///
/// [code] is what the UI translates (`BasePageState.resolveLocalizedMessage`).
/// [message] is text the server sent for a code the app does not know, or
/// empty; it is never an exception's `toString()`, which is developer text
/// and may leak internals. Build failures from exceptions with
/// `failureFrom` (core_error) so every layer maps them the same way.
sealed class AppFailure extends Equatable {
  const AppFailure({required this.message, this.code, this.originalError});
  final String message;

  /// Stable code for this failure; see [ApiCode].
  final ApiCode? code;
  final Object? originalError;

  @override
  List<Object?> get props => [message, code, originalError];
}

/// Remote API call failed (4xx/5xx).
final class ServerFailure extends AppFailure {
  const ServerFailure({
    required super.message,
    super.code,
    this.statusCode,
    super.originalError,
  });

  /// HTTP status as text, e.g. `"404"`.
  final String? statusCode;

  @override
  List<Object?> get props => [message, code, originalError, statusCode];
}

/// No network connectivity, or the request timed out.
final class NetworkFailure extends AppFailure {
  const NetworkFailure({
    super.message = '',
    super.code = ApiCode.networkError,
    super.originalError,
  });
}

/// Local storage read/write failed.
final class CacheFailure extends AppFailure {
  const CacheFailure({required super.message, super.code, super.originalError});
}

/// Auth token expired or invalid — triggers session teardown.
final class AuthFailure extends AppFailure {
  const AuthFailure({
    super.message = '',
    super.code = ApiCode.sessionExpired,
    super.originalError,
  });
}

/// SSL certificate mismatch — potential MITM.
final class SecurityFailure extends AppFailure {
  const SecurityFailure({
    super.message = '',
    super.code = ApiCode.sslPinningFailed,
    super.originalError,
  });
}

/// Business rule violation (validation, insufficient balance, etc.)
final class BusinessFailure extends AppFailure {
  const BusinessFailure({required super.message, super.code, super.originalError});
}

/// The write was stored in the outbox and will be sent automatically once the
/// device is back online. Not an error from the user's point of view: show it
/// as "saved, will sync", not as a failure.
final class QueuedFailure extends AppFailure {
  const QueuedFailure({
    super.message = '',
    super.code = ApiCode.queuedOffline,
    this.idempotencyKey,
    super.originalError,
  });

  /// The key the queued request will be replayed with.
  final String? idempotencyKey;

  @override
  List<Object?> get props => [message, code, originalError, idempotencyKey];
}

/// Catch-all for truly unexpected errors.
final class UnexpectedFailure extends AppFailure {
  const UnexpectedFailure({super.message = '', super.code, super.originalError});
}
