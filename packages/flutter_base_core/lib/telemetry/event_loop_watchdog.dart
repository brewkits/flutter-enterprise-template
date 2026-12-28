import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/scheduler.dart';
import 'package:flutter_base_core/utils/log_util.dart';

/// Periodic Event Loop Watchdog for detecting main thread blocking.
///
/// A timer that should fire every [interval] fires late when something keeps
/// the main thread busy. How late says for how long: a delay above
/// [jankThreshold] drops frames, one above [freezeThreshold] looks frozen.
class EventLoopWatchdog {
  EventLoopWatchdog({
    this.interval = const Duration(milliseconds: 100),
    this.jankThreshold = const Duration(milliseconds: 100),
    this.freezeThreshold = const Duration(milliseconds: 500),
  });

  final Duration interval;
  final Duration jankThreshold;
  final Duration freezeThreshold;

  Timer? _timer;
  bool _isRunning = false;

  void start() {
    // Timer.periodic runs unconditionally once started, so this must never
    // be armed outside debug builds — it has no business costing cycles in
    // a shipped app.
    if (!kDebugMode) return;
    if (_isRunning) return;
    _isRunning = true;

    final sinceLastTick = Stopwatch()..start();
    _timer = Timer.periodic(interval, (_) {
      final late = sinceLastTick.elapsed - interval;
      sinceLastTick.reset();
      // The system pauses the timers of an app that is not in front.
      final lifecycle = SchedulerBinding.instance.lifecycleState;
      if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;

      if (late > freezeThreshold) {
        Log.e('EventLoopWatchdog: the main thread was blocked for ${late.inMilliseconds} ms; the app looked frozen');
      } else if (late > jankThreshold) {
        Log.w('EventLoopWatchdog: the main thread was busy for ${late.inMilliseconds} ms; frames were dropped');
      }
    });
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _isRunning = false;
  }
}
