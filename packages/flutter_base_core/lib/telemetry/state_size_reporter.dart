import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_base_core/utils/log_util.dart';

/// Reports on the serialized size of state objects.
/// Inspired by KMP's StateSizeReporter.
///
/// Large state objects (e.g. containing huge lists of data) can cause Jank
/// (dropped frames) when hydrated/serialized on the main thread.
class StateSizeReporter {
  /// Warn developers when State JSON exceeds this size.
  static const int warnSerializationSizeBytes = 10 * 1024; // 10KB

  static void checkStateSize(String stateName, Object? state) {
    if (!kDebugMode) return;
    if (state == null) return;

    try {
      // Prefer the actual serialized size via toJson() when the state
      // supports it (e.g. Freezed models used with HydratedBloc) — this is
      // what actually gets written to disk/IPC. Falls back to toString(),
      // which is only a rough proxy and can under/over-estimate real size.
      String stringRepresentation;
      try {
        final json = (state as dynamic).toJson();
        stringRepresentation = jsonEncode(json);
      } on Object {
        // Covers both "no toJson()" (NoSuchMethodError) and "toJson() exists
        // but returns something jsonEncode can't handle" (e.g. a nested
        // non-encodable field) — either way, fall back to the toString()
        // proxy rather than silently skipping the size check.
        stringRepresentation = state.toString();
      }
      final sizeBytes = utf8.encode(stringRepresentation).length;

      if (sizeBytes > warnSerializationSizeBytes) {
        Log.w(
          '⚠️ STATE SIZE WARNING: \n'
          'The state "$stateName" is approximately ${sizeBytes / 1024} KB.\n'
          'States larger than 10KB can cause UI Jank if serialized. \n'
          'Consider using pagination or storing large data outside of the immediate UI State.',
        );
      }
    } on Object catch (_) {
      // Ignore serialization errors for non-serializable states
    }
  }
}
