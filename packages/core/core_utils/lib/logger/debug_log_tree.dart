import 'dart:developer' as dev;

import 'package:core_utils/logger/log_level.dart';
import 'package:core_utils/logger/log_tree.dart';
import 'package:flutter/foundation.dart';

/// Console tree — only active in debug builds.
///
/// Logs to both [dev.log] (Dart DevTools) and [print] (IDE console).
/// Returns immediately in release builds to avoid any output.
///
/// Usage:
/// ```dart
/// Log.plant(DebugLogTree());
/// ```
class DebugLogTree extends LogTree {
  @override
  void log(
    LogLevel level,
    dynamic message, {
    DateTime? time,
    Object? error,
    StackTrace? stackTrace,
    String name = '',
  }) {
    if (!kDebugMode) return;

    final messageString = message is String ? message : message.toString();

    dev.log(
      messageString,
      time: time,
      name: name,
      error: error,
      stackTrace: stackTrace,
      level: level.value,
    );
    // This tree's whole job is console output, and it already returned above
    // unless kDebugMode. dev.log alone is not enough: it does not surface in
    // a plain `flutter run` console, which is where this output is wanted.
    // ignore: avoid_print
    print(
      '[${level.name.toUpperCase()}]'
      '${name.isNotEmpty ? ' [$name]' : ''}'
      ' $messageString'
      '${error != null ? ' | Error: $error' : ''}'
      '${stackTrace != null ? '\n$stackTrace' : ''}',
    );
  }
}
