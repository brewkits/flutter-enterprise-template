import 'dart:async';
import 'dart:collection';

import 'package:core_domain/services/i_performance_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_base_core/infrastructure/analytics/i_analytics_service.dart';
import 'package:flutter_base_core/infrastructure/performance/user_breadcrumb.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

/// Real-user monitoring: time to interactive, screen traces and a
/// breadcrumb trail. Traces and events go to whatever [IPerformanceService]
/// and [IAnalyticsService] are registered (no-ops in the base,
/// Firebase with `flutter_base_firebase`).
@lazySingleton
class RumService {
  final _breadcrumbBuffer = ListQueue<UserBreadcrumb>(50);
  final _ttiStopwatch = Stopwatch();

  PerformanceTrace? _performanceTrace;
  bool _isTtiCaptured = false;
  double? _ttiMs;

  static T? _service<T extends Object>() => GetIt.I.isRegistered<T>() ? GetIt.I<T>() : null;

  /// Starts measuring time to interactive. Called before DI, so the start-up
  /// trace exists only if a performance service is already registered.
  void startTTI() {
    if (_ttiStopwatch.isRunning) return;
    _ttiStopwatch.start();
    _performanceTrace = _service<IPerformanceService>()?.startTrace('app_startup_tti');
  }

  Future<void> stopTTI({
    String screenName = 'unknown',
    Duration? manualTTI,
  }) async {
    if (_isTtiCaptured) return;

    if (manualTTI != null) {
      _ttiMs = manualTTI.inMilliseconds.toDouble();
    } else if (_ttiStopwatch.isRunning) {
      _ttiStopwatch.stop();
      _ttiMs = _ttiStopwatch.elapsedMilliseconds.toDouble();
    } else {
      return;
    }

    _isTtiCaptured = true;

    addBreadcrumb('performance', 'TTI captured: ${_ttiMs}ms', data: {'screen': screenName});

    if (kDebugMode) {
      debugPrint('🚀 [RUM] Time To Interactive [$screenName]: ${_ttiMs}ms');
    }

    final analytics = _service<IAnalyticsService>();
    if (analytics != null) {
      unawaited(
        analytics.logEvent(
          name: 'tti_measured',
          parameters: {'screen': screenName, 'tti_ms': _ttiMs?.toInt() ?? 0},
        ),
      );
    }

    final trace = _performanceTrace;
    if (trace != null) {
      trace
        ..putAttribute('screen', screenName)
        ..incrementMetric('tti_ms', _ttiMs?.toInt() ?? 0);
      await trace.stop();
      _performanceTrace = null;
    }
  }

  final _screenTraces = <String, PerformanceTrace>{};

  Future<void> startScreenTrace(String screenName) async {
    final performance = _service<IPerformanceService>();
    if (performance == null) return;
    try {
      _screenTraces[screenName] = performance.startTrace(_sanitizeTraceName('screen_$screenName'));
    } on Object catch (_) {
      // Tracing must never break navigation.
    }
  }

  Future<void> stopScreenTrace(String screenName) async {
    final trace = _screenTraces.remove(screenName);
    if (trace != null) {
      await trace.stop();
    }
  }

  String _sanitizeTraceName(String name) {
    return name
        .replaceAll('/', '_')
        .replaceAll('-', '_')
        .replaceAll(RegExp('^_+'), '')
        .replaceAll(RegExp(r'[^a-zA-Z0-9_\- ]'), '');
  }

  /// Adds a breadcrumb to the ring buffer.
  void addBreadcrumb(
    String category,
    String message, {
    Map<String, dynamic>? data,
  }) {
    final breadcrumb = UserBreadcrumb(
      category: category,
      message: message,
      timestamp: DateTime.now(),
      data: data,
    );

    if (_breadcrumbBuffer.length >= 50) {
      _breadcrumbBuffer.removeFirst();
    }
    _breadcrumbBuffer.add(breadcrumb);
  }

  /// Returns the current trail of breadcrumbs.
  List<UserBreadcrumb> getBreadcrumbTrail() => _breadcrumbBuffer.toList();

  /// Gets the captured TTI in milliseconds.
  double? get ttiMs => _ttiMs;
}
