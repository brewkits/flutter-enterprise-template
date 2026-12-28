import 'package:core_utils/logger/log_level.dart';
import 'package:core_utils/logger/log_tree.dart';
import 'package:core_utils/logger/pii_sanitizer.dart';
import 'package:flutter/foundation.dart';

/// Decorator tree that enforces PII sanitization policy by build type.
///
/// Port of kmp_base's `PiiRedactingTree`:
///
/// | Build   | DEBUG/INFO              | WARNING/ERROR                |
/// |---------|-------------------------|------------------------------|
/// | Debug   | Pass through as-is      | Pass through as-is           |
/// | Release | **Dropped entirely**    | Forward with PII sanitised   |
///
/// Dropping DEBUG/INFO in release prevents accidental data leaks via verbose
/// repository or ViewModel logs. WARNING/ERROR reach the crash-reporting
/// delegate (e.g. [CrashlyticsLogTree]) with all known PII patterns replaced.
///
/// Usage:
/// ```dart
/// Log.plant(PiiRedactingTree(CrashlyticsLogTree()));
/// ```
class PiiRedactingTree extends LogTree {
  PiiRedactingTree(this._delegate);

  /// The tree that receives sanitised (or raw, in debug) log events.
  final LogTree _delegate;

  @override
  LogTree? get delegate => _delegate;

  @override
  void log(
    LogLevel level,
    dynamic message, {
    DateTime? time,
    Object? error,
    StackTrace? stackTrace,
    String name = '',
  }) {
    // Debug builds: pass through raw for maximum debuggability.
    if (kDebugMode) {
      _delegate.log(level, message,
          time: time, error: error, stackTrace: stackTrace, name: name);
      return;
    }

    // Release: drop verbose logs entirely to reduce attack surface.
    if (level.value < LogLevel.warning.value) return;

    // WARNING and ERROR: sanitise then forward.
    final sanitised = PiiSanitizer.sanitize(message);
    _delegate.log(level, sanitised,
        time: time, error: error, stackTrace: stackTrace, name: name);
  }
}
