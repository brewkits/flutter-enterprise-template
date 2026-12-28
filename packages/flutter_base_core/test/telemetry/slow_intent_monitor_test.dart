import 'package:flutter_base_core/telemetry/slow_intent_monitor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SlowIntentMonitor', () {
    late SlowIntentMonitor monitor;

    setUp(() {
      monitor = SlowIntentMonitor();
    });

    test('does not crash when endTiming is called without startTiming', () {
      expect(
        () => monitor.endTiming(1, 'TestContext'),
        returnsNormally,
      );
    });

    test('handles standard lifecycle without crashing', () {
      expect(() {
        monitor.startTiming(1);
        monitor.endTiming(1, 'TestContext');
      }, returnsNormally);
    });
  });
}
