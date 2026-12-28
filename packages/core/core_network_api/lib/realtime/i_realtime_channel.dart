/// One event received on a realtime channel.
class RealtimeEvent {
  const RealtimeEvent({required this.type, required this.data, this.id});

  /// Server-assigned id, used to resume after a reconnect (`Last-Event-ID`).
  /// `null` when the server sent none.
  final String? id;

  /// Event name (`event:` in SSE). `message` when the server sent none.
  final String type;

  /// Raw payload (`data:` lines joined with `\n`). Usually JSON.
  final String data;

  /// Sent by a server when the resume point is too old to replay: the client
  /// missed events and must reload its state from scratch.
  static const resetType = 'reset';

  bool get isReset => type == resetType;

  @override
  String toString() => 'RealtimeEvent(id: $id, type: $type)';
}

/// Connection state of a realtime channel.
enum RealtimeStatus {
  /// Not started, or stopped with [IRealtimeChannel.close].
  idle,

  /// First connection attempt in progress.
  connecting,

  /// Connected; events flow.
  open,

  /// The connection dropped; waiting to reconnect (with backoff).
  reconnecting,

  /// Stopped for good: the server refused the stream (e.g. HTTP 403/404).
  failed,
}

/// A server-to-client stream of events that survives dropped connections.
///
/// Implementations reconnect on their own and resume from the last event they
/// delivered, so a consumer sees every event once, in order, as long as the
/// server still holds it. When it does not, the consumer gets an event with
/// [RealtimeEvent.isReset] and must reload.
abstract interface class IRealtimeChannel {
  /// Events, in order, without duplicates across reconnects.
  Stream<RealtimeEvent> get events;

  /// Connection state changes, starting with the current one.
  Stream<RealtimeStatus> get status;

  RealtimeStatus get currentStatus;

  /// Id of the last event delivered; sent as `Last-Event-ID` on reconnect.
  String? get lastEventId;

  /// Starts (or restarts after [close]) the connection loop.
  void connect();

  /// Stops the connection loop and closes the current connection.
  Future<void> close();

  /// Releases the streams. The channel cannot be used afterwards.
  Future<void> dispose();
}
