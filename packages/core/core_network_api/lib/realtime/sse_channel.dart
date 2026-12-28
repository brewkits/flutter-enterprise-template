import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:core_network_api/realtime/i_realtime_channel.dart';
import 'package:core_network_api/realtime/sse_parser.dart';
import 'package:dio/dio.dart';

/// [IRealtimeChannel] over Server-Sent Events, carried by the app's own [Dio].
///
/// Because the stream is an ordinary GET through the app's Dio, it gets the
/// same interceptors as every other request: auth header and token refresh,
/// HMAC signing, SSL pinning, logging. The interceptors that must not touch a
/// stream are switched off per request (`no-cache`, `doNotRetry`); this class
/// does its own reconnecting.
///
/// Guarantees:
/// - **Resume.** Each reconnect sends `Last-Event-ID` with the id of the last
///   event delivered, so the server can replay what was missed.
/// - **No duplicates.** An event whose numeric id is not greater than the last
///   one delivered is dropped (a server replaying a little too much).
/// - **Dead connections are noticed.** No byte (data or heartbeat comment)
///   for [idleTimeout] counts as a dropped connection.
/// - **Backoff.** Reconnects wait [minBackoff] doubling up to [maxBackoff],
///   with full jitter, and start over once a connection opens. A server's
///   `retry:` field replaces [minBackoff].
/// - **Permanent refusals stop it.** HTTP 400, 403, 404 and 410 end in
///   [RealtimeStatus.failed]; 401 is left to the token refresh interceptor
///   and retried like a dropped connection.
class SseChannel implements IRealtimeChannel {
  SseChannel({
    required Dio dio,
    required this.path,
    this.queryParameters,
    String? lastEventId,
    this.idleTimeout = const Duration(seconds: 45),
    this.minBackoff = const Duration(seconds: 1),
    this.maxBackoff = const Duration(seconds: 30),
    Random? random,
  }) : _dio = dio,
       _lastEventId = lastEventId,
       _random = random ?? Random();

  final Dio _dio;
  final String path;
  final Map<String, dynamic>? queryParameters;
  final Duration idleTimeout;
  Duration minBackoff;
  final Duration maxBackoff;
  final Random _random;

  final _events = StreamController<RealtimeEvent>.broadcast();
  final _status = StreamController<RealtimeStatus>.broadcast();

  String? _lastEventId;
  RealtimeStatus _current = RealtimeStatus.idle;
  bool _running = false;
  int _attempt = 0;
  CancelToken? _cancel;
  Timer? _idle;
  Completer<void>? _wake;

  /// Number of connections opened so far (for diagnostics and tests).
  int connections = 0;

  @override
  Stream<RealtimeEvent> get events => _events.stream;

  @override
  Stream<RealtimeStatus> get status async* {
    yield _current;
    yield* _status.stream;
  }

  @override
  RealtimeStatus get currentStatus => _current;

  @override
  String? get lastEventId => _lastEventId;

  @override
  void connect() {
    if (_running) return;
    _running = true;
    _attempt = 0;
    unawaited(_loop());
  }

  @override
  Future<void> close() async {
    _running = false;
    _idle?.cancel();
    _cancel?.cancel('closed');
    final wake = _wake;
    if (wake != null && !wake.isCompleted) wake.complete();
    _setStatus(RealtimeStatus.idle);
  }

  @override
  Future<void> dispose() async {
    await close();
    await _events.close();
    await _status.close();
  }

  Future<void> _loop() async {
    _setStatus(RealtimeStatus.connecting);
    while (_running) {
      final permanent = await _connectOnce();
      if (!_running) return;
      if (permanent) {
        _running = false;
        _setStatus(RealtimeStatus.failed);
        return;
      }
      _setStatus(RealtimeStatus.reconnecting);
      await _sleep(_backoff());
    }
  }

  /// One connection, until it ends. Returns whether the failure is permanent.
  Future<bool> _connectOnce() async {
    final cancel = _cancel = CancelToken();
    try {
      final response = await _dio.get<ResponseBody>(
        path,
        queryParameters: queryParameters,
        cancelToken: cancel,
        options: Options(
          responseType: ResponseType.stream,
          receiveTimeout: idleTimeout,
          headers: <String, dynamic>{
            'Accept': 'text/event-stream',
            'Cache-Control': 'no-cache',
            if (_lastEventId != null) 'Last-Event-ID': _lastEventId,
          },
          extra: const <String, dynamic>{'no-cache': true, 'doNotRetry': true},
        ),
      );
      final body = response.data;
      if (body == null) return false;

      connections++;
      _attempt = 0;
      _setStatus(RealtimeStatus.open);
      _touch(cancel);

      final text = body.stream
          .map((chunk) {
            _touch(cancel);
            return chunk;
          })
          .cast<List<int>>()
          .transform(utf8.decoder);
      await for (final event in text.transform(
        SseParser(onRetry: (d) => minBackoff = d),
      )) {
        if (!_running) break;
        _deliver(event);
      }
      return false;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e) && !_running) return false;
      final code = e.response?.statusCode;
      return code == 400 || code == 403 || code == 404 || code == 410;
    } on Object {
      // A broken body (connection reset mid-stream) is a dropped connection.
      return false;
    } finally {
      _idle?.cancel();
    }
  }

  void _deliver(RealtimeEvent event) {
    final id = event.id;
    if (id != null && !event.isReset) {
      final last = int.tryParse(_lastEventId ?? '');
      final next = int.tryParse(id);
      if (last != null && next != null && next <= last) return;
      _lastEventId = id;
    } else if (id != null) {
      _lastEventId = id;
    }
    _events.add(event);
  }

  /// Restarts the idle watchdog: no bytes for [idleTimeout] aborts the
  /// connection so the loop reconnects.
  void _touch(CancelToken token) {
    _idle?.cancel();
    _idle = Timer(idleTimeout, () => token.cancel('idle'));
  }

  Duration _backoff() {
    final cap = min(
      maxBackoff.inMilliseconds,
      minBackoff.inMilliseconds * pow(2, _attempt).toInt(),
    );
    _attempt++;
    // Full jitter, but never less than minBackoff / 2 so a flapping server is
    // not hammered.
    final half = minBackoff.inMilliseconds ~/ 2;
    return Duration(milliseconds: half + _random.nextInt(max(1, cap - half + 1)));
  }

  Future<void> _sleep(Duration d) {
    final wake = _wake = Completer<void>();
    final timer = Timer(d, () {
      if (!wake.isCompleted) wake.complete();
    });
    return wake.future.whenComplete(timer.cancel);
  }

  void _setStatus(RealtimeStatus s) {
    if (_current == s) return;
    _current = s;
    if (!_status.isClosed) _status.add(s);
  }
}
