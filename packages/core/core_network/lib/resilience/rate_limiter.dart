import 'package:core_utils/log_util.dart';

/// Client-side rate limiter using a sliding-window counter.
///
/// Ported from `kmp_base`'s `ClientSideRateLimiter.kt`. Protects sensitive
/// endpoints (e.g. login, OTP verification) from local brute-force attempts.
/// This complements server-side rate limiting and provides immediate,
/// offline-capable protection.
///
/// Usage:
/// ```dart
/// final limiter = RateLimiter(name: 'login', maxAttempts: 5, window: Duration(minutes: 5));
///
/// if (!limiter.checkAndRecord()) {
///   final cooldown = limiter.remainingCooldown;
///   showError('Too many attempts. Try again in ${cooldown.inSeconds}s.');
///   return;
/// }
/// // proceed with the request
/// ```
class RateLimiter {
  RateLimiter({
    required this.name,
    this.maxAttempts = 5,
    this.window = const Duration(minutes: 5),
  });

  /// Human-readable identifier for logging (e.g. "login", "otp_verify").
  final String name;

  /// Maximum number of attempts allowed within the [window].
  final int maxAttempts;

  /// Duration of the sliding window.
  final Duration window;

  final List<DateTime> _attempts = [];

  /// Checks if a new attempt is allowed. Records the attempt if allowed.
  ///
  /// Returns `true` if the attempt is permitted, `false` if the rate limit
  /// has been exceeded. Thread-safe in Dart's single-threaded model.
  bool checkAndRecord() {
    _prune();
    if (_attempts.length >= maxAttempts) {
      Log.w(
        'RateLimiter[$name]: Rate limit exceeded: '
        '${_attempts.length}/$maxAttempts in ${window.inSeconds}s window',
      );
      return false;
    }
    _attempts.add(DateTime.now());
    return true;
  }

  /// Duration until the oldest attempt expires and a new attempt becomes available.
  ///
  /// Returns [Duration.zero] if the limit has not been reached.
  Duration get remainingCooldown {
    _prune();
    if (_attempts.length < maxAttempts) return Duration.zero;
    if (_attempts.isEmpty) return Duration.zero;
    final oldest = _attempts.first;
    final elapsed = DateTime.now().difference(oldest);
    final remaining = window - elapsed;
    return remaining.isNegative ? Duration.zero : remaining;
  }

  /// Number of attempts remaining before the limit is hit.
  int get remainingAttempts {
    _prune();
    return (maxAttempts - _attempts.length).clamp(0, maxAttempts);
  }

  /// Manually resets the limiter (e.g. after a successful login).
  void reset() {
    _attempts.clear();
    Log.d('RateLimiter[$name]: manually reset');
  }

  /// Removes attempts that are outside the sliding window.
  void _prune() {
    final cutoff = DateTime.now().subtract(window);
    _attempts.removeWhere((t) => t.isBefore(cutoff));
  }
}
