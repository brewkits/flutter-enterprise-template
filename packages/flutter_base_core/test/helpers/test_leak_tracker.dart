import 'dart:async';
import 'package:flutter_test/flutter_test.dart';

/// Test utility to detect memory leaks in tests by tracking references and
/// asserting that they are garbage collected.
///
/// It uses weak references and forces garbage collection pressure if objects
/// are still alive at the end of the test.
class TestLeakTracker {
  final List<({WeakReference<Object> ref, String name})> _tracked = [];

  /// Registers an object to be watched for memory leaks.
  void watch(Object instance, String name) {
    _tracked.add((ref: WeakReference(instance), name: name));
  }

  /// Asserts that all watched objects have been garbage collected.
  ///
  /// If any objects are still alive, it triggers garbage collection pressure.
  /// If they remain alive after pressure, it throws an [AssertionError].
  Future<void> assertNoLeaks() async {
    // 1. Give some time for objects to be GC'd naturally
    await Future<void>.delayed(const Duration(milliseconds: 50));

    // 2. Trigger GC pressure if any object is still alive
    if (_tracked.any((e) => e.ref.target != null)) {
      for (var i = 0; i < 15; i++) {
        // Allocate ~32MB of memory in each iteration to force GC
        final list = List<int>.generate(4000000, (index) => index);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        // Prevent compiler optimization from tree-shaking the allocation
        // ignore: unused_local_variable
        final hash = list.hashCode;
      }
    }

    // 3. Final assertion
    final leaks = _tracked.where((e) => e.ref.target != null).toList();
    if (leaks.isNotEmpty) {
      final names = leaks.map((e) => e.name).join(', ');
      throw AssertionError(
        '🚩 Memory leak detected! The following objects were not garbage collected: $names.\n'
        'Ensure that all StreamSubscriptions, timers, or global listeners holding onto them are cancelled in onClose/dispose.',
      );
    }
  }
}
