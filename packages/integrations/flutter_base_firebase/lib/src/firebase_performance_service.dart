import 'dart:async';

import 'package:core_domain/services/i_performance_service.dart';
import 'package:firebase_performance/firebase_performance.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_base_core/utils/log_util.dart';

class FirebasePerformanceService implements IPerformanceService {
  FirebasePerformanceService([@visibleForTesting FirebasePerformance? performance])
    : _perf = performance ?? (_enabled ? FirebasePerformance.instance : null);

  static const bool _enabled = bool.fromEnvironment('ENABLE_FIREBASE', defaultValue: true);
  final FirebasePerformance? _perf;

  @override
  PerformanceTrace startTrace(String name) {
    if (!_enabled || _perf == null) {
      return const _NoOpPerformanceTrace();
    }
    final trace = _perf.newTrace(name);
    // Platform channel calls are ordered — stop() will execute after start()
    // completes on the native side even without awaiting here.
    unawaited(trace.start());
    return _FirebasePerformanceTrace(trace);
  }
}

class _FirebasePerformanceTrace implements PerformanceTrace {
  _FirebasePerformanceTrace(this._trace);

  final Trace _trace;

  @override
  void putAttribute(String key, String value) {
    _trace.putAttribute(key, value);
  }

  @override
  void incrementMetric(String name, int value) {
    _trace.incrementMetric(name, value);
  }

  @override
  Future<void> stop() async {
    try {
      await _trace.stop();
    } on Exception catch (e) {
      Log.e('PerformanceTrace: failed to stop trace', error: e);
    }
  }
}

class _NoOpPerformanceTrace implements PerformanceTrace {
  const _NoOpPerformanceTrace();

  @override
  void putAttribute(String key, String value) {}

  @override
  void incrementMetric(String name, int value) {}

  @override
  Future<void> stop() async {}
}
