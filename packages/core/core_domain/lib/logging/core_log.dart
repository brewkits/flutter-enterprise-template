import 'dart:developer' as developer;

/// Receives a log line from a package below `flutter_base_core`, with the
/// same arguments as `dart:developer`'s `log`.
typedef CoreLogHandler = void Function(
  String message, {
  int level,
  String name,
  Object? error,
  StackTrace? stackTrace,
});

/// Logging for the `core_*` packages, which cannot depend on
/// `flutter_base_core`'s `Log`. Until the app routes it (`Log.captureCoreLogs`
/// in `flutter_base_core`, called by `runFlutterBase`), lines go to
/// `dart:developer`; after that they pass through the app's log trees, with
/// PII redaction and crash reporting.
///
/// Levels follow `package:logging`: 800 info, 900 warning, 1000 error.
abstract final class CoreLog {
  static CoreLogHandler handler = _toDeveloperLog;

  static void log(
    String message, {
    int level = 800,
    String name = 'core',
    Object? error,
    StackTrace? stackTrace,
  }) =>
      handler(message, level: level, name: name, error: error, stackTrace: stackTrace);

  static void _toDeveloperLog(
    String message, {
    int level = 800,
    String name = 'core',
    Object? error,
    StackTrace? stackTrace,
  }) =>
      developer.log(message, level: level, name: name, error: error, stackTrace: stackTrace);
}
