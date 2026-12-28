// util/timer_controller.dart
//
// Throttle/Debounce controllers - simplified version

import 'dart:async';

import 'package:flutter/widgets.dart';

/// Base class for time-controlled callbacks.
abstract class TimerController {
  TimerController({required this.duration});
  final Duration duration;
  Timer? _timer;

  void call(VoidCallback callback);

  VoidCallback? wrap(VoidCallback? callback) {
    if (callback == null) return null;
    return () => call(callback);
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
  }

  void dispose() => cancel();

  bool get isPending => _timer?.isActive ?? false;

  @protected
  set timer(Timer? value) {
    _timer?.cancel();
    _timer = value;
  }

  @protected
  Timer? get timer => _timer;
}

/// Throttler: Executes immediately, blocks subsequent calls for [duration].
///
/// Use for: Preventing spam clicks on buttons, navigation.
/// Example: final t = Throttler(); onTap: t.wrap(() => submit());
///          final t = Throttler(duration: Duration(seconds: 1)); // Custom duration
/// Default: 500ms
class Throttler extends TimerController {
  Throttler({super.duration = defaultDuration});
  static const Duration defaultDuration = Duration(milliseconds: 500);
  bool _isThrottled = false;

  @override
  void call(VoidCallback callback) {
    if (_isThrottled) return;
    callback();
    _isThrottled = true;
    timer = Timer(duration, () => _isThrottled = false);
  }

  void reset() {
    cancel();
    _isThrottled = false;
  }

  bool get isThrottled => _isThrottled;

  @override
  void dispose() {
    super.dispose();
    _isThrottled = false;
  }
}

/// Debouncer: Delays execution until user stops calling for [duration].
///
/// Use for: Search input, real-time filtering.
/// Example: final d = Debouncer(); onChanged: (text) => d.call(() => search(text));
///          final d = Debouncer(duration: Duration(milliseconds: 500)); // Custom duration
/// Default: 300ms
class Debouncer extends TimerController {
  Debouncer({super.duration = defaultDuration});
  static const Duration defaultDuration = Duration(milliseconds: 300);

  @override
  void call(VoidCallback callback) {
    timer?.cancel();
    timer = Timer(duration, callback);
  }

  void flush(VoidCallback callback) {
    cancel();
    callback();
  }
}
