import 'package:flutter_base_core/infrastructure/performance/rum_service.dart';

/// Legacy bridge for TTI tracking.
/// Now delegates to [RumService] for unified monitoring.
class TtiTracker {
  TtiTracker._();

  static final Stopwatch _stopwatch = Stopwatch();
  static RumService? _rumService;

  /// Injects the RumService instance once DI is ready.
  static void setRumService(RumService service) {
    _rumService = service;
    // If the timer was started early, we can pass context here if needed
  }

  /// Records the cold-start timestamp.
  static void init() {
    _stopwatch.start();
  }

  /// Records TTI for [screenName].
  static Future<void> markInteractive(String screenName) async {
    if (!_stopwatch.isRunning) return;
    final duration = _stopwatch.elapsed;
    _stopwatch.stop();

    if (_rumService != null) {
      await _rumService!.stopTTI(screenName: screenName, manualTTI: duration);
    }
  }
}
