import 'dart:async';
import 'dart:convert';

import 'package:core_network_api/realtime/i_realtime_channel.dart';

/// Parses a `text/event-stream` body into [RealtimeEvent]s, following the
/// WHATWG Server-Sent Events rules that matter for a client:
///
/// - lines end with `\n`, `\r\n` or `\r`; an empty line dispatches the event;
/// - `data:` lines are joined with `\n`; an event without data is dropped;
/// - `id:` sets the last event id (an id containing NUL is ignored) and it
///   carries over to later events that have none;
/// - `retry:` (digits only) is reported through [onRetry];
/// - lines starting with `:` are comments (heartbeats);
/// - one leading space after the colon is removed.
class SseParser extends StreamTransformerBase<String, RealtimeEvent> {
  const SseParser({this.onRetry});

  /// Called with the reconnection delay the server asked for.
  final void Function(Duration delay)? onRetry;

  @override
  Stream<RealtimeEvent> bind(Stream<String> stream) {
    String? lastId;
    var type = '';
    var data = StringBuffer();
    var hasData = false;

    void reset() {
      type = '';
      data = StringBuffer();
      hasData = false;
    }

    return stream
        .transform(const LineSplitter())
        .transform(
          StreamTransformer<String, RealtimeEvent>.fromHandlers(
            handleData: (line, sink) {
              if (line.isEmpty) {
                if (hasData) {
                  sink.add(
                    RealtimeEvent(
                      id: lastId,
                      type: type.isEmpty ? 'message' : type,
                      data: data.toString(),
                    ),
                  );
                }
                reset();
                return;
              }
              if (line.startsWith(':')) return;

              final colon = line.indexOf(':');
              final field = colon < 0 ? line : line.substring(0, colon);
              var value = colon < 0 ? '' : line.substring(colon + 1);
              if (value.startsWith(' ')) value = value.substring(1);

              switch (field) {
                case 'event':
                  type = value;
                case 'data':
                  if (hasData) data.write('\n');
                  data.write(value);
                  hasData = true;
                case 'id':
                  if (!value.contains('\u0000')) lastId = value;
                case 'retry':
                  final ms = int.tryParse(value);
                  if (ms != null && RegExp(r'^\d+$').hasMatch(value)) {
                    onRetry?.call(Duration(milliseconds: ms));
                  }
              }
            },
          ),
        );
  }
}
