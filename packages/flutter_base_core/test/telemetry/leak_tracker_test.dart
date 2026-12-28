import 'package:flutter_base_core/telemetry/leak_tracker.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LeakTracker', () {
    test('watch handles object without crashing', () {
      final tracker = LeakTracker(
        gracePeriod: const Duration(milliseconds: 100),
      );
      final obj = Object();

      expect(() => tracker.watch(obj, 'TestObject'), returnsNormally);
    });

    test('watch handles null target safely (indirectly via WeakReference)', () {
      final tracker = LeakTracker(
        gracePeriod: const Duration(milliseconds: 10),
      );

      // ignore: avoid_redundant_argument_values
      expect(() => tracker.watch(Object(), 'TemporaryObject'), returnsNormally);
    });
  });
}
