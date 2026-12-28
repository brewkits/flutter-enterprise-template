/// Thrown when a write could not be sent and was stored in the outbox
/// instead. It will be sent automatically once the device is back online.
///
/// This is not a failure of the user's action: callers should treat it as
/// "saved, pending sync" rather than show an error.
class QueuedOfflineException implements Exception {
  const QueuedOfflineException({this.idempotencyKey});

  /// The key the request will be replayed with; lets the caller match the
  /// queued write with its later outcome.
  final String? idempotencyKey;

  @override
  String toString() => 'QueuedOfflineException(idempotencyKey: $idempotencyKey)';
}
