import 'dart:async';
import 'dart:collection';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_base_core/logger/log_level.dart';
import 'package:flutter_base_core/logger/log_tree.dart';
import 'package:flutter_base_core/logger/pii_sanitizer.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:get_it/get_it.dart';
import 'package:flutter_base_core/infrastructure/performance/rum_service.dart';

/// Firebase Crashlytics tree — WARNING + ERROR in release builds.
///
/// Features ported from the original monolithic `Log` class:
/// - **Breadcrumb trail**: 50-entry ring attached to every crash report
/// - **Trace ID correlation**: `Zone.current[#traceId]` prefix for production debugging
/// - **Screen tracking**: [setScreen] auto-called by `BasePageState.initState()`
/// - **User ID masking**: [setUserId] keeps first 4 chars only
/// - **LogSink extension**: Optional [LogSink] for routing to Sentry / Datadog
///
/// Usage:
/// ```dart
/// Log.plant(CrashlyticsLogTree(sink: SentrySink()));
/// ```
class CrashlyticsLogTree extends LogTree implements LogContextTree {
  CrashlyticsLogTree({
    LogSink? sink,
    @visibleForTesting FirebaseCrashlytics? crashlytics,
    @visibleForTesting bool enabled = !kDebugMode,
  }) : _sink = sink,
       _injected = crashlytics,
       _enabled = enabled;

  final LogSink? _sink;
  final FirebaseCrashlytics? _injected;

  /// Release and profile builds only: `DebugLogTree` handles debug builds.
  final bool _enabled;

  // Read when first needed: the tree is planted before Firebase has started.
  FirebaseCrashlytics get _crashlytics => _injected ?? FirebaseCrashlytics.instance;
  final _breadcrumbs = ListQueue<String>(50);

  @override
  void log(
    LogLevel level,
    dynamic message, {
    DateTime? time,
    Object? error,
    StackTrace? stackTrace,
    String name = '',
  }) {
    if (!_enabled) return;

    final sanitised = PiiSanitizer.sanitize(message);
    final messageString =
        sanitised is String ? sanitised : sanitised.toString();

    _addBreadcrumb('${level.name.toUpperCase()}: $messageString');

    // Only WARNING + ERROR reach Crashlytics recordError.
    if (level.value < LogLevel.warning.value) return;

    final traceId = Zone.current[#traceId] as String?;
    final prefix =
        traceId != null ? '[trace:${traceId.length > 8 ? traceId.substring(0, 8) : traceId}] ' : '';
    final fullMessage = '$prefix$messageString';

    // Correlation for production debugging.
    if (traceId != null) {
      _crashlytics.setCustomKey('x_trace_id', traceId);
    }

    // Attach breadcrumbs to the crash report.
    _crashlytics.setCustomKey(
      'breadcrumbs',
      _breadcrumbs.join('\n'),
    );

    _crashlytics.recordError(
      error == null ? fullMessage : PiiSanitizer.sanitizeError(error),
      stackTrace,
      reason: fullMessage,
    );

    _sink?.onError(error, stackTrace, message: fullMessage);
  }

  /// Records the active screen name to Crashlytics for crash context.
  ///
  /// Called automatically by `BasePageState.initState()`. No-op in debug mode.
  @override
  void setScreen(String screenName) {
    if (!_enabled) return;
    _crashlytics.setCustomKey('current_screen', screenName);
  }

  /// Attaches a masked user identifier to every subsequent Crashlytics report.
  ///
  /// Only the first 4 characters are kept. Pass `null` to clear on logout.
  @override
  void setUserId(String? userId) {
    if (!_enabled) return;
    final masked = userId != null && userId.length > 4
        ? '${userId.substring(0, 4)}***'
        : userId ?? '';
    _crashlytics.setUserIdentifier(masked);
  }

  /// Manually add a breadcrumb (e.g. user tap, navigation).
  @override
  void addBreadcrumb(String message, {String category = 'navigation'}) =>
      _addBreadcrumb('${PiiSanitizer.sanitize(message)}', category: category);

  void _addBreadcrumb(String message, {String category = 'log'}) {
    if (_breadcrumbs.length >= 50) {
      _breadcrumbs.removeFirst();
    }
    final timestamp = DateTime.now().toIso8601String().substring(11, 19);
    _breadcrumbs.add('[$timestamp] $message');
    _sink?.onBreadcrumb(message, category: category);

    // Structured RUM breadcrumb if DI is ready.
    try {
      if (GetIt.I.isRegistered<RumService>()) {
        GetIt.I<RumService>().addBreadcrumb(category, message);
      }
    } on Object catch (_) {}
  }
}
