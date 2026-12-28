import 'package:flutter/foundation.dart';
import 'package:flutter_base_core/utils/log_util.dart';

/// Monitors the time taken to process an event or state change.
/// Inspired by KMP's Slow Intent Threshold.
///
/// If an event takes longer than [slowIntentThreshold] to process synchronously
/// on the main thread, it will cause visible lag (Jank).
class SlowIntentMonitor {
  SlowIntentMonitor({
    this.slowIntentThreshold = const Duration(
      milliseconds: 16,
    ), // 1 frame at 60fps
  });

  final Duration slowIntentThreshold;
  final Map<int, Stopwatch> _stopwatches = {};

  void startTiming(int eventId) {
    if (!kDebugMode) return;
    _stopwatches[eventId] = Stopwatch()..start();
  }

  void endTiming(int eventId, String contextName) {
    if (!kDebugMode) return;

    final stopwatch = _stopwatches.remove(eventId);
    if (stopwatch == null) return;

    stopwatch.stop();
    if (stopwatch.elapsed > slowIntentThreshold) {
      Log.w(
        '🐢 SLOW INTENT DETECTED: \n'
        'Processing in "$contextName" took ${stopwatch.elapsedMilliseconds}ms.\n'
        'This exceeds the 16ms frame budget and will cause visible UI Jank. \n'
        'Move heavy computation to an Isolate using compute().',
      );
    }
  }
}
