/// Thrown when SSL certificate pinning fails in production.
///
/// Unlike a generic [DioException], this type is catchable at the app layer
/// so the UI can show a graceful "Please update your app" screen instead of
/// crashing or silently failing.
///
/// ## Handling in the app layer
///
/// Catch [SslPinningException] in the global error boundary
/// (e.g. `runZonedGuarded`, `FlutterError.onError`, or a top-level
/// `BlocObserver`) and navigate to a dedicated maintenance/update screen:
///
/// ```dart
/// if (error is SslPinningException) {
///   router.go(AppPageRoute.sslError);
///   return;
/// }
/// ```
///
/// ## Hard-fail vs Soft-fail
///
/// - **Hard-fail** (current default): app refuses all requests and surfaces
///   this exception. Use when the API handles PII or financial data.
/// - **Soft-fail** (opt-in): catch this exception and allow read-only/offline
///   mode while prompting the user to update. Only appropriate for non-sensitive
///   endpoints.
class SslPinningException implements Exception {
  const SslPinningException({required this.host, required this.fingerprint});

  /// The hostname that failed pinning validation.
  final String host;

  /// The SHA-256 fingerprint presented by the server.
  final String fingerprint;

  @override
  String toString() =>
      'SslPinningException: Certificate mismatch for $host '
      '(received: $fingerprint). '
      'The server certificate may have rotated — please update the app.';
}
