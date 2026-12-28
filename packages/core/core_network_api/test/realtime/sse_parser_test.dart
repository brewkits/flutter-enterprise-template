import 'package:core_network_api/realtime/i_realtime_channel.dart';
import 'package:core_network_api/realtime/sse_parser.dart';
import 'package:flutter_test/flutter_test.dart';

Future<List<RealtimeEvent>> parse(List<String> chunks, {void Function(Duration)? onRetry}) =>
    Stream<String>.fromIterable(chunks).transform(SseParser(onRetry: onRetry)).toList();

void main() {
  test('an event is dispatched on the blank line', () async {
    final events = await parse(['id: 7\nevent: order.created\ndata: {"a":1}\n\n']);
    expect(events.single.id, '7');
    expect(events.single.type, 'order.created');
    expect(events.single.data, '{"a":1}');
  });

  test('fields split across chunks, CRLF and CR line endings', () async {
    final events = await parse(['id: 1\r\nda', 'ta: x\r\n\r\n', 'data: y\r\r']);
    expect(events.map((e) => e.data), ['x', 'y']);
  });

  test('several data lines are joined with a newline', () async {
    final events = await parse(['data: a\ndata: b\n\n']);
    expect(events.single.data, 'a\nb');
  });

  test('comments (heartbeats) and events without data are dropped', () async {
    final events = await parse([': ping\n\nevent: x\n\n', 'data: z\n\n']);
    expect(events.single.data, 'z');
    expect(events.single.type, 'message');
  });

  test('the last id carries over to events that have none', () async {
    final events = await parse(['id: 4\ndata: a\n\ndata: b\n\n']);
    expect(events.map((e) => e.id), ['4', '4']);
  });

  test('only one leading space is removed', () async {
    final events = await parse(['data:  two spaces\n\n']);
    expect(events.single.data, ' two spaces');
  });

  test('retry is reported only when it is all digits', () async {
    final seen = <Duration>[];
    await parse(['retry: 2500\nretry: 1x\ndata: a\n\n'], onRetry: seen.add);
    expect(seen, [const Duration(milliseconds: 2500)]);
  });

  test('a reset event is recognised', () async {
    final events = await parse(['id: 9\nevent: reset\ndata: {}\n\n']);
    expect(events.single.isReset, isTrue);
  });
}
