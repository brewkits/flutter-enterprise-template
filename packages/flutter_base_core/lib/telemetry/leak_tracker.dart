import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_base_core/utils/log_util.dart';

/// Lightweight memory leak detector inspired by KMP's LeakCanaryBridge.
///
/// Tracks objects that should be GC'd after disposal (e.g. Blocs/Cubits after onClose).
/// If the object is still alive after [gracePeriod], it logs a severe warning.
class LeakTracker {
  LeakTracker({
    this.gracePeriod = const Duration(seconds: 5),
  });

  /// The time to wait before checking if the object was garbage collected.
  final Duration gracePeriod;

  /// Dart's Finalizer is used to execute a callback when an object is GC'd.
  static final Finalizer<String> _finalizer = Finalizer<String>((name) {
    if (kDebugMode) {
      Log.d('✅ [LeakTracker] $name was successfully collected.');
    }
  });

  /// Watches an instance for memory leaks.
  ///
  /// Call this when the object is considered "closed" or "disposed".
  void watch(Object instance, String name) {
    if (!kDebugMode) return; // Only track in debug mode to save resources

    // Attach the finalizer so we know if it gets collected
    _finalizer.attach(instance, name, detach: instance);

    // Create a WeakReference to check if it's still alive later
    final weakRef = WeakReference(instance);

    // Check later
    // Dart gives no way to force a collection, so "still reachable" here is
    // a hint, not proof: the GC may simply not have run yet. It used to be
    // logged as an error, which fired on almost every page change and
    // trained people to ignore it. Confirm a real leak in DevTools' memory
    // view, or with package:leak_tracker in tests.
    Timer(gracePeriod, () {
      if (weakRef.target != null) {
        Log.w(
          'LeakTracker: $name is still reachable ${gracePeriod.inSeconds}s '
          'after close. Possibly a leak (or the GC has not run yet); check '
          'for StreamSubscriptions, Timers or controllers left open.',
        );
      }
    });
  }
}
