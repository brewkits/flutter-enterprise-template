/// Exception thrown by [ConnectivityInterceptor] when a request is attempted without an active
/// network connection. Callers receive a typed exception instead of Dio's cryptic
/// timeout or socket exceptions.
class NoConnectivityException implements Exception {
  const NoConnectivityException([
    this.message =
        'No internet connection. Please check your network settings.',
  ]);

  final String message;

  @override
  String toString() => 'NoConnectivityException: $message';
}
