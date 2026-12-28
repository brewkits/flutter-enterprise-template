import 'dart:async';

import 'package:core_domain/constants/enum/api_code.dart';
import 'package:core_domain/result/app_failure.dart';
import 'package:core_error/api_exception.dart';
import 'package:core_error/circuit_open_exception.dart';
import 'package:core_error/no_connectivity_exception.dart';
import 'package:core_error/queued_offline_exception.dart';
import 'package:core_error/ssl_pinning_exception.dart';
import 'package:core_error/unauthorized_exception.dart';

/// The one place that turns anything thrown below the repository into an
/// [AppFailure].
///
/// Every failure that leaves here has a [ApiCode] the UI can translate,
/// except a server code the app does not know, which keeps the server's own
/// message. Nothing here ever uses an exception's `toString()` as user text.
///
/// | Thrown | Failure | Code |
/// |---|---|---|
/// | `QueuedOfflineException` | `QueuedFailure` | `queuedOffline` |
/// | `UnauthorizedException`, server code `auth.005` | `AuthFailure` | `sessionExpired` |
/// | `ApiException` with `networkError`, `NoConnectivityException`, `TimeoutException` | `NetworkFailure` | `networkError` |
/// | `CircuitOpenException` | `ServerFailure` | `serviceUnavailable` |
/// | `SslPinningException` | `SecurityFailure` | `sslPinningFailed` |
/// | other `ApiException` | `ServerFailure` | its own code, else from the HTTP status |
/// | anything else (including `Error`s) | `UnexpectedFailure` | none |
AppFailure failureFrom(Object error) {
  switch (error) {
    case final AppFailure failure:
      return failure;
    case final QueuedOfflineException e:
      return QueuedFailure(idempotencyKey: e.idempotencyKey, originalError: e);
    case UnauthorizedException():
      return AuthFailure(originalError: error);
    case final ApiException e:
      return _fromApi(e);
    case NoConnectivityException():
    case TimeoutException():
      return NetworkFailure(originalError: error);
    case CircuitOpenException():
      return ServerFailure(
        message: '',
        code: ApiCode.serviceUnavailable,
        originalError: error,
      );
    case SslPinningException():
      return SecurityFailure(originalError: error);
    default:
      return UnexpectedFailure(originalError: error);
  }
}

AppFailure _fromApi(ApiException e) {
  final code = e.code ?? ApiCode.forHttpStatus(e.httpCode);
  if (code == ApiCode.networkError) {
    return NetworkFailure(originalError: e);
  }
  // Only a session the interceptor gave up on (UnauthorizedException) or a
  // server that says so ends the session. A plain 401 reaching here comes
  // from a public endpoint, such as a wrong password at login, and must not
  // log the user out.
  if (code == ApiCode.sessionExpired) {
    return AuthFailure(originalError: e);
  }
  return ServerFailure(
    // A code the app knows is translated by the UI; only an unknown one
    // falls back to what the server said.
    message: code == null || code.isUnknown ? (e.message ?? '') : '',
    code: code,
    statusCode: e.httpCode?.toString(),
    originalError: e,
  );
}
