import 'package:core_utils/logger/log_level.dart';

/// Pluggable logging backend. Implement and plant into [Log].
///
/// Inspired by Timber / kmp_base's Tree pattern, each tree decides independently
/// how to handle logs based on level, message, and build type.
///
/// Built-in implementations:
/// - [DebugLogTree]: Console output — debug builds only
/// - [CrashlyticsLogTree]: Firebase Crashlytics — WARNING + ERROR in release
/// - [PiiRedactingTree]: Decorator that redacts PII before delegating
///
/// Usage:
/// ```dart
/// // In main(), before runApp():
/// Log.plant(DebugLogTree());
/// Log.plant(PiiRedactingTree(CrashlyticsLogTree()));
/// ```
abstract class LogTree {
  /// The tree this one wraps, or `null` when it is not a decorator.
  ///
  /// [Log.setScreen], [Log.setUserId] and [Log.addBreadcrumb] walk this chain
  /// to reach a [LogContextTree] that sits behind a decorator. Without it
  /// they would silently no-op under the documented
  /// `PiiRedactingTree(CrashlyticsLogTree())` composition, since the planted
  /// tree is then the decorator, not the crash-reporting tree itself.
  LogTree? get delegate => null;

  /// Called when a log is written.
  ///
  /// Implementations decide how to handle the log based on [level],
  /// [message], and optional [error] / [stackTrace].
  void log(
    LogLevel level,
    dynamic message, {
    DateTime? time,
    Object? error,
    StackTrace? stackTrace,
    String name = '',
  });
}

/// A tree that also takes the current screen, user and breadcrumbs, such as
/// a crash reporter's. `Log.setScreen`, `Log.setUserId` and
/// `Log.addBreadcrumb` reach every planted tree that implements it.
abstract interface class LogContextTree {
  void setScreen(String screenName);
  void setUserId(String? userId);
  void addBreadcrumb(String message, {String category = 'navigation'});
}
