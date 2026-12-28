import 'dart:io';

import 'package:core_network_api/realtime/i_realtime_channel.dart';
import 'package:core_network_api/realtime/sse_channel.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// A tiny SSE server: each connection is handed to [onConnect], which writes
/// and closes as the test wants.
class _Server {
  _Server._(this._http);

  final HttpServer _http;
  final requests = <HttpRequest>[];
  late Future<void> Function(HttpRequest req, int n) onConnect;

  static Future<_Server> start() async {
    final s = _Server._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));
    s._http.listen((req) async {
      s.requests.add(req);
      await s.onConnect(req, s.requests.length);
    });
    return s;
  }

  String get base => 'http://127.0.0.1:${_http.port}';

  Future<void> close() => _http.close(force: true);
}

HttpResponse openStream(HttpRequest req) {
  final res = req.response
    ..statusCode = 200
    ..bufferOutput = false;
  res.headers.contentType = ContentType('text', 'event-stream');
  return res;
}

void main() {
  late _Server server;
  late SseChannel channel;

  setUp(() async {
    server = await _Server.start();
  });

  tearDown(() async {
    await channel.dispose();
    await server.close();
  });

  SseChannel newChannel({Duration idle = const Duration(seconds: 5)}) => channel = SseChannel(
    dio: Dio(BaseOptions(baseUrl: server.base)),
    path: '/stream',
    idleTimeout: idle,
    minBackoff: const Duration(milliseconds: 20),
    maxBackoff: const Duration(milliseconds: 40),
  );

  test('delivers events and reports the connection as open', () async {
    server.onConnect = (req, _) async {
      openStream(req).write('id: 1\nevent: order.created\ndata: {"id":"o1"}\n\n');
    };
    newChannel();
    final first = channel.events.first;
    channel.connect();

    final e = await first.timeout(const Duration(seconds: 5));
    expect(e.type, 'order.created');
    expect(channel.currentStatus, RealtimeStatus.open);
    expect(server.requests.single.headers.value('accept'), 'text/event-stream');
  });

  test('reconnects with Last-Event-ID after a drop and drops replayed duplicates', () async {
    server.onConnect = (req, n) async {
      final res = openStream(req);
      if (n == 1) {
        res.write('id: 1\ndata: a\n\nid: 2\ndata: b\n\n');
        await res.close(); // dropped
      } else {
        // The server replays a little too much: id 2 again, then 3.
        res.write('id: 2\ndata: b\n\nid: 3\ndata: c\n\n');
      }
    };
    newChannel();
    final got = channel.events.take(3).map((e) => e.data).toList();
    channel.connect();

    expect(await got.timeout(const Duration(seconds: 5)), ['a', 'b', 'c']);
    expect(server.requests[1].headers.value('last-event-id'), '2');
    expect(channel.lastEventId, '3');
    expect(channel.connections, 2);
  });

  test('a silent connection (no data, no heartbeat) is treated as dropped', () async {
    server.onConnect = (req, n) async {
      final res = openStream(req);
      if (n == 1) {
        res.write(': connected\n\n'); // then nothing at all
      } else {
        res.write('id: 1\ndata: after-idle\n\n');
      }
    };
    newChannel(idle: const Duration(milliseconds: 300));
    final first = channel.events.first;
    channel.connect();

    expect((await first.timeout(const Duration(seconds: 5))).data, 'after-idle');
    expect(server.requests.length, 2);
  });

  test('a permanent refusal (404) stops the channel instead of hammering', () async {
    server.onConnect = (req, _) async {
      req.response.statusCode = 404;
      await req.response.close();
    };
    newChannel();
    final failed = channel.status.firstWhere((s) => s == RealtimeStatus.failed);
    channel.connect();

    await failed.timeout(const Duration(seconds: 5));
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(server.requests.length, 1);
  });

  test('a 503 is retried', () async {
    server.onConnect = (req, n) async {
      if (n == 1) {
        req.response.statusCode = 503;
        await req.response.close();
        return;
      }
      openStream(req).write('id: 1\ndata: ok\n\n');
    };
    newChannel();
    final first = channel.events.first;
    channel.connect();

    expect((await first.timeout(const Duration(seconds: 5))).data, 'ok');
  });

  test('close stops reconnecting', () async {
    server.onConnect = (req, _) async {
      await openStream(req).close();
    };
    newChannel();
    channel.connect();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await channel.close();
    // A request already on the wire when close() ran may still reach the
    // server a moment later (seen under load); after that, nothing new.
    await Future<void>.delayed(const Duration(milliseconds: 100));
    final seen = server.requests.length;
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(server.requests.length, seen);
    expect(channel.currentStatus, RealtimeStatus.idle);
  });
}
