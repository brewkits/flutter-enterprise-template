import 'package:core_domain/logging/core_log.dart';
import 'package:core_utils/logger/log_level.dart';
import 'package:core_utils/logger/log_tree.dart';
import 'package:core_utils/logger/pii_sanitizer.dart';

/// External sink for routing log events to observability backends (e.g. Sentry,
/// Datadog).
///
/// Pass one to [CrashlyticsLogTree] when planting it in `main()` — the sink is
/// invoked for the WARNING/ERROR events and breadcrumbs that tree records.
abstract class LogSink {
  void onBreadcrumb(String message, {String category});
  void onError(
    Object? error,
    StackTrace? stackTrace, {
    required String message,
  });
}

/// Unified logging utility with pluggable tree-based backends.
///
/// ## Migration from monolithic Log
///
/// The previous implementation hardcoded `kDebugMode` checks and direct
/// Crashlytics calls inside `_log()`. This refactored version uses the
/// **Tree pattern** (from kmp_base) where each tree decides independently
/// how to handle logs.
///
/// ### Before (monolithic):
/// ```dart
/// Log.d('hello');  // kDebugMode check inside _log()
/// ```
///
/// ### After (tree pattern):
/// ```dart
/// Log.plant(DebugLogTree());
/// Log.plant(PiiRedactingTree(CrashlyticsLogTree(sink: SentrySink())));
/// Log.d('hello');  // dispatched to all planted trees
/// ```
///
/// ## Backward compatibility
///
/// All existing call sites (`Log.d`, `Log.w`, `Log.e`, `Log.sanitize`,
/// `Log.setScreen`, `Log.setUserId`, `Log.formatForSecurity`) continue to
/// work unchanged. The only new requirement is calling [Log.plant] in `main()`
/// before `runApp()`.
class Log {
  Log._();

  // ── Tree forest ────────────────────────────────────────────────────────

  static final _trees = <LogTree>[];

  /// Plants a logging tree. The tree will receive all subsequent log calls.
  ///
  /// Idempotent by shape: planting a tree whose class, and the classes of
  /// the trees it wraps, match one already planted is a no-op, to prevent
  /// double-recording (e.g. Activity recreation on Android). Two decorators
  /// around different trees, such as `PiiRedactingTree(CrashlyticsLogTree())`
  /// and `PiiRedactingTree(MyRemoteTree())`, are both kept; comparing the
  /// outer class alone dropped the second one silently.
  /// Routes the `core_*` packages' [CoreLog] lines through these trees, so
  /// they get PII redaction and reach crash reporting. `runFlutterBase`
  /// calls it in the app and in the background isolate.
  static void captureCoreLogs() {
    CoreLog.handler = (message, {level = 800, name = 'core', error, stackTrace}) {
      if (level >= 1000) {
        e(message, error: error, stackTrace: stackTrace, name: name);
      } else if (level >= 900) {
        w(message, error: error, stackTrace: stackTrace, name: name);
      } else {
        d(message, name: name);
      }
    };
  }

  static void plant(LogTree tree) {
    final shape = _shape(tree);
    if (_trees.any((t) => _sameShape(_shape(t), shape))) return;
    _trees.add(tree);
  }

  static List<Type> _shape(LogTree tree) {
    final types = <Type>[];
    LogTree? t = tree;
    // A decorator chain is a few trees long; the cap guards against a cycle.
    while (t != null && types.length < 16) {
      types.add(t.runtimeType);
      t = t.delegate;
    }
    return types;
  }

  static bool _sameShape(List<Type> a, List<Type> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// Removes a specific tree.
  static void uproot(LogTree tree) {
    _trees.remove(tree);
  }

  /// Removes all planted trees. Useful in tests.
  static void uprootAll() => _trees.clear();

  /// Returns the number of planted trees (useful for testing).
  static int treeCount() => _trees.length;

  // ── Public logging API (preserved) ─────────────────────────────────────

  /// Error — dispatched to all planted trees.
  static void e(
    dynamic message, {
    DateTime? time,
    Object? error,
    StackTrace? stackTrace,
    String name = '',
  }) {
    _dispatch(
      LogLevel.error,
      message,
      time: time,
      error: error,
      stackTrace: stackTrace,
      name: name,
    );
  }

  /// Debug — dispatched to all planted trees.
  static void d(dynamic message, {DateTime? time, String name = ''}) {
    _dispatch(LogLevel.debug, message, time: time, name: name);
  }

  /// Warning — dispatched to all planted trees.
  static void w(
    dynamic message, {
    DateTime? time,
    Object? error,
    StackTrace? stackTrace,
    String name = '',
  }) {
    _dispatch(
      LogLevel.warning,
      message,
      time: time,
      error: error,
      stackTrace: stackTrace,
      name: name,
    );
  }

  /// Info — dispatched to all planted trees.
  static void i(dynamic message, {DateTime? time, String name = ''}) {
    _dispatch(LogLevel.info, message, time: time, name: name);
  }

  // ── Dispatch ───────────────────────────────────────────────────────────

  static void _dispatch(
    LogLevel level,
    dynamic message, {
    DateTime? time,
    Object? error,
    StackTrace? stackTrace,
    String name = '',
  }) {
    for (final tree in _trees) {
      try {
        tree.log(level, message,
            time: time, error: error, stackTrace: stackTrace, name: name);
        // Fail-safe: a bad tree must never take the app down with it, so
        // this deliberately catches Error as well as Exception — a tree
        // throwing StateError would otherwise kill every later log call.
        // ignore: avoid_catches_without_on_clauses
      } catch (_) {}
    }
  }

  // ── Sanitization (delegated to PiiSanitizer) ───────────────────────────

  /// Helper to mask sensitive data before logging.
  static dynamic sanitize(dynamic input) => PiiSanitizer.sanitize(input);

  /// Masks a secret string before it is used in logging or assertions.
  static String formatForSecurity(String value) =>
      PiiSanitizer.formatForSecurity(value);

  // ── Screen / User context ──────────────────────────────────────────────

  /// Every planted [LogContextTree], including ones sitting behind a
  /// decorator such as [PiiRedactingTree].
  static Iterable<LogContextTree> get _contextTrees sync* {
    for (final planted in _trees) {
      for (LogTree? tree = planted; tree != null; tree = tree.delegate) {
        if (tree is LogContextTree) yield tree as LogContextTree;
      }
    }
  }

  /// Manually add a breadcrumb (e.g. user tap, navigation).
  ///
  /// Routes to [LogContextTree.addBreadcrumb] if one is planted.
  static void addBreadcrumb(
    String message, {
    String category = 'navigation',
  }) {
    for (final tree in _contextTrees) {
      tree.addBreadcrumb(message, category: category);
    }
  }

  /// Records the active screen name to Crashlytics for crash context.
  ///
  /// Called automatically by `BasePageState.initState()`. Routes to
  /// [LogContextTree.setScreen] if one is planted.
  static void setScreen(String screenName) {
    for (final tree in _contextTrees) {
      tree.setScreen(screenName);
    }
  }

  /// Attaches a masked user identifier to every subsequent Crashlytics report.
  ///
  /// Only the first 4 characters are kept. Pass `null` to clear on logout.
  /// Routes to [LogContextTree.setUserId] if one is planted.
  static void setUserId(String? userId) {
    for (final tree in _contextTrees) {
      tree.setUserId(userId);
    }
  }
}
