import 'package:flutter/foundation.dart';
import 'package:flutter_base_core/logger/log_level.dart';
import 'package:flutter_base_core/logger/log_tree.dart';
import 'package:flutter_base_core/logger/pii_sanitizer.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// Routes [Log] events to Sentry as Breadcrumbs / captured exceptions.
///
/// Registered in [main] via [Log.setSink]. No-op when SENTRY_DSN is empty
/// (dev builds).
class SentryLogSink implements LogSink {
  const SentryLogSink();

  @override
  void onBreadcrumb(String message, {String category = 'log'}) {
    Sentry.addBreadcrumb(
      Breadcrumb(
        message: message,
        category: category,
        timestamp: DateTime.now().toUtc(),
      ),
    );
  }

  @override
  void onError(
    Object? error,
    StackTrace? stackTrace, {
    required String message,
  }) {
    Sentry.captureException(
      error ?? message,
      stackTrace: stackTrace,
    );
  }
}

/// Sends release-build logs to a [LogSink] alone: breadcrumbs for every
/// level, captured events for warnings and errors. Used when Sentry is on and
/// Firebase is not, where `CrashlyticsLogTree` cannot run.
class SinkLogTree extends LogTree {
  SinkLogTree(this._sink, {@visibleForTesting bool enabled = !kDebugMode}) : _enabled = enabled;

  final LogSink _sink;
  final bool _enabled;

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
    final text = '${PiiSanitizer.sanitize(message)}';
    _sink.onBreadcrumb('${level.name.toUpperCase()}: $text');
    if (level.value < LogLevel.warning.value) return;
    _sink.onError(error, stackTrace, message: text);
  }
}
