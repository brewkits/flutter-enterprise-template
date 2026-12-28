/// Log severity levels for the tree-based logging system.
///
/// Replaces the previous magic-number approach (`0` = debug, `1` = warn, `2` = error)
/// with a proper enum. Ordinal ordering is guaranteed by [value]: any level with a
/// higher value is strictly more severe.
///
/// ```dart
/// if (level.value >= LogLevel.warning.value) {
///   // WARNING and ERROR
/// }
/// ```
enum LogLevel implements Comparable<LogLevel> {
  /// Detailed debug information — disabled in release builds.
  debug(0),

  /// Informational messages — disabled in release builds.
  info(1),

  /// Warning messages indicating potential issues.
  warning(2),

  /// Error messages with optional stack traces — always recorded.
  error(3);

  const LogLevel(this.value);

  /// Numeric severity. Higher = more severe.
  final int value;

  @override
  int compareTo(LogLevel other) => value.compareTo(other.value);
}
