import 'dart:async';

import 'package:flutter/widgets.dart';

class CountDownTimer with WidgetsBindingObserver {
  CountDownTimer({
    required this.startValue,
    required this.onTick,
    this.endValue = 0,
    this.duration = const Duration(seconds: 1),
  }) : _currentValue = startValue {
    WidgetsBinding.instance.addObserver(this);
  }
  final int startValue;
  final int endValue;
  final Duration duration;
  final void Function(int) onTick;

  Timer? _timer;
  int _currentValue;
  DateTime? _pausedTime;

  void start() {
    _timer?.cancel();
    // Run out: start over (e.g. a second "resend OTP").
    if (_currentValue <= endValue) _currentValue = startValue;
    // Re-register the observer in case cancel() removed it (e.g. resend OTP).
    // removeObserver is a no-op if not registered, so this is always safe.
    WidgetsBinding.instance.removeObserver(this);
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(duration, (timer) {
      if (_currentValue > endValue) {
        onTick(_currentValue);
        _currentValue--;
      } else {
        onTick(endValue);
        cancel();
      }
    });
  }

  /// Cancels the timer and removes the lifecycle observer.
  ///
  /// Must be called when the owning widget is disposed. If [start] was called,
  /// this stops the timer. If [start] was never called, this still removes the
  /// [WidgetsBindingObserver] that was registered in the constructor to prevent
  /// a memory leak.
  void cancel() {
    _timer?.cancel();
    _timer = null;
    WidgetsBinding.instance.removeObserver(this);
  }

  /// Alias for [cancel]. Call this in [State.dispose] to release resources.
  void dispose() => cancel();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        if (_timer?.isActive ?? false) {
          _pausedTime = DateTime.now();
          _timer?.cancel();
        }
      case AppLifecycleState.resumed:
        if (_pausedTime != null) {
          final timeInBackground = DateTime.now().difference(_pausedTime!);
          final ticksMissed = timeInBackground.inMicroseconds ~/ duration.inMicroseconds;

          _currentValue -= ticksMissed;
          _pausedTime = null;

          if (_currentValue > endValue) {
            start();
          } else {
            onTick(endValue);
            cancel();
          }
        }
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        // No-op
        break;
    }
  }
}
