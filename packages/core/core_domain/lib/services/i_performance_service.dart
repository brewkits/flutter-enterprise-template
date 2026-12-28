abstract class IPerformanceService {
  /// Starts a named trace and returns a handle to stop it later.
  ///
  /// Callers must call [stop] on the returned [PerformanceTrace] when the
  /// measured operation completes, even in error paths.
  PerformanceTrace startTrace(String name);
}

/// Handle returned by [IPerformanceService.startTrace].
abstract class PerformanceTrace {
  /// Records a string attribute on this trace.
  void putAttribute(String key, String value);

  /// Records an integer metric on this trace.
  void incrementMetric(String name, int value);

  /// Stops the trace and flushes it to the backend.
  Future<void> stop();
}
