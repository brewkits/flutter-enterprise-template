import 'dart:async';

import 'package:core_network_api/realtime/i_realtime_channel.dart';

/// In-memory realtime channel: the test pushes events and statuses.
class FakeRealtimeChannel implements IRealtimeChannel {
  final _events = StreamController<RealtimeEvent>.broadcast();
  final _status = StreamController<RealtimeStatus>.broadcast();
  RealtimeStatus _current = RealtimeStatus.idle;
  String? _last;
  int connects = 0;
  bool disposed = false;

  void push(RealtimeEvent e) {
    if (e.id != null) _last = e.id;
    _events.add(e);
  }

  void setStatus(RealtimeStatus s) {
    _current = s;
    _status.add(s);
  }

  @override
  Stream<RealtimeEvent> get events => _events.stream;

  @override
  Stream<RealtimeStatus> get status => _status.stream;

  @override
  RealtimeStatus get currentStatus => _current;

  @override
  String? get lastEventId => _last;

  @override
  void connect() {
    connects++;
    setStatus(RealtimeStatus.open);
  }

  @override
  Future<void> close() async => setStatus(RealtimeStatus.idle);

  @override
  Future<void> dispose() async {
    disposed = true;
    await _events.close();
    await _status.close();
  }
}
