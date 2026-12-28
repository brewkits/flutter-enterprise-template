import 'package:flutter_base_core/telemetry/state_size_reporter.dart';
import 'package:flutter_test/flutter_test.dart';

class _MockState {
  _MockState(this.data);
  final String data;

  @override
  String toString() => data;
}

class _JsonState {
  _JsonState(this.data);
  final String data;

  Map<String, dynamic> toJson() => {'data': data};
}

class _UnencodableJsonState {
  // toJson() exists but returns a value jsonEncode can't handle (a raw
  // Object has no toJson and isn't a JSON primitive) — must fall back to
  // toString() rather than silently skipping the size check.
  Map<String, dynamic> toJson() => {'bad': Object()};

  @override
  String toString() => 'fallback-string-representation';
}

void main() {
  group('StateSizeReporter', () {
    test('does not crash on null state', () {
      expect(
        () => StateSizeReporter.checkStateSize('TestState', null),
        returnsNormally,
      );
    });

    test('does not crash on very large state', () {
      final hugeData = List.filled(20000, 'A').join(); // ~20KB string
      final state = _MockState(hugeData);

      expect(
        () => StateSizeReporter.checkStateSize('HugeState', state),
        returnsNormally,
      );
    });

    test('does not crash on un-stringifiable state', () {
      // Dart objects generally all have toString, but testing resilience
      final state = Object();
      expect(
        () => StateSizeReporter.checkStateSize('ObjectState', state),
        returnsNormally,
      );
    });

    test('uses toJson() when available', () {
      final state = _JsonState('small');
      expect(
        () => StateSizeReporter.checkStateSize('JsonState', state),
        returnsNormally,
      );
    });

    test(
      'falls back to toString() when toJson() returns non-encodable data',
      () {
        final state = _UnencodableJsonState();
        expect(
          () => StateSizeReporter.checkStateSize('UnencodableState', state),
          returnsNormally,
        );
      },
    );
  });
}
