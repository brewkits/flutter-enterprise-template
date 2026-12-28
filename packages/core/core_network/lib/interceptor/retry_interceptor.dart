import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:core_network/interceptor/replayable_body.dart';
import 'package:core_utils/log_util.dart';
import 'package:dio/dio.dart';

/// [RetryInterceptor] handles transient network failures by re-executing
/// requests using the SAME Dio instance to preserve all interceptors (HMAC, Auth, etc.).
///
/// [dioFactory] is a lazy getter so that [RetryInterceptor] can be added to a
/// [Dio] instance during construction without a circular reference — the factory
/// closure captures the variable that will be assigned after construction.
class RetryInterceptor extends Interceptor {
  RetryInterceptor({
    required Dio Function() dioFactory,
    this.maxRetries = 3,
    this.retryInterval = const Duration(seconds: 1),
    this.maxTotalRetryTime = const Duration(seconds: 45),
    Random? random,
  })  : _dioFactory = dioFactory,
        _random = random ?? Random();

  final Dio Function() _dioFactory;
  final int maxRetries;
  final Duration retryInterval;

  /// No retry starts once this much time has passed since the first attempt
  /// failed, so a user is not left waiting for minutes (each attempt can
  /// itself take a full timeout).
  final Duration maxTotalRetryTime;

  final Random _random;

  static const _startedAtKey = 'retry_started_at';

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final extra = err.requestOptions.extra;
    final retryCount = (extra['retry_count'] as int?) ?? 0;

    final startedAt = (extra[_startedAtKey] as DateTime?) ?? DateTime.now();
    extra[_startedAtKey] = startedAt;

    if (_shouldRetry(err) && retryCount < maxRetries) {
      final newRetryCount = retryCount + 1;
      // A server that says when to come back (429 or 503 with Retry-After)
      // is obeyed instead of our own backoff; if that is later than the
      // retry budget allows, the error goes back to the caller now.
      final backoff =
          retryAfter(err.response, DateTime.now()) ??
          _calculateBackoff(newRetryCount);
      final elapsed = DateTime.now().difference(startedAt);
      if (elapsed + backoff > maxTotalRetryTime) {
        Log.w(
          'RetryInterceptor: not retrying ${err.requestOptions.path}: '
          '${elapsed.inSeconds}s spent, limit ${maxTotalRetryTime.inSeconds}s',
        );
        return super.onError(err, handler);
      }

      Log.w(
        'RetryInterceptor: Retrying ${err.requestOptions.path} ($newRetryCount/$maxRetries) in ${backoff.inMilliseconds}ms',
      );

      await Future<void>.delayed(backoff);

      try {
        final options = err.requestOptions;
        options.extra['retry_count'] = newRetryCount;
        makeBodyReplayable(options);

        // Use the original Dio instance's fetch method so the retry goes through
        // ALL interceptors again (HMAC re-signing, auth headers, etc.).
        final response = await _dioFactory().fetch<dynamic>(options);
        return handler.resolve(response);
      } on DioException catch (retryErr) {
        return super.onError(retryErr, handler);
      }
    }

    return super.onError(err, handler);
  }

  bool _shouldRetry(DioException err) {
    if (err.requestOptions.extra['doNotRetry'] == true) return false;

    // [FIX]: Allow retry for POST/PATCH if explicitly marked as idempotent.
    // This is useful for requests with Idempotency-Keys or safe mutations.
    final method = err.requestOptions.method.toUpperCase();
    final isIdempotent = err.requestOptions.extra['isIdempotent'] == true;

    if ((method == 'POST' || method == 'PATCH') && !isIdempotent) {
      return false;
    }

    // Network-level failures
    if (err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.sendTimeout ||
        err.type == DioExceptionType.receiveTimeout ||
        err.type == DioExceptionType.connectionError ||
        (err.type == DioExceptionType.unknown &&
            err.error is SocketException)) {
      return true;
    }

    // Server-side transient failures: 502 Bad Gateway, 503 Service Unavailable.
    // These are typically caused by upstream deploys, load-balancer hiccups, or
    // brief overload — retrying with backoff usually resolves them without user
    // intervention. 500 Internal Server Error is intentionally excluded: it
    // indicates a persistent server bug that retrying will not fix.
    final statusCode = err.response?.statusCode;
    if (statusCode == HttpStatus.badGateway ||
        statusCode == HttpStatus.serviceUnavailable) {
      return true;
    }

    // 429 Too Many Requests: the request was not processed, so it is safe to
    // send again once the server's wait (Retry-After) is over.
    if (statusCode == HttpStatus.tooManyRequests) return true;

    return false;
  }

  /// How long the server asked us to wait before trying again, from a
  /// `Retry-After` header in seconds (`120`) or as an HTTP date. Null when
  /// the header is missing or unreadable. A date in the past means now.
  /// Also used by the outbox, which keeps a row back for that long.
  static Duration? retryAfter(Response<dynamic>? response, DateTime now) {
    final value = response?.headers.value('retry-after')?.trim();
    if (value == null || value.isEmpty) return null;
    final seconds = int.tryParse(value);
    if (seconds != null) {
      return seconds < 0 ? null : Duration(seconds: seconds);
    }
    try {
      final at = HttpDate.parse(value);
      final wait = at.difference(now.toUtc());
      return wait.isNegative ? Duration.zero : wait;
    } on HttpException {
      return null;
    } on FormatException {
      return null;
    }
  }

  /// Quadratic backoff (1 s, 4 s, 9 s by default) with "equal jitter": half
  /// of it fixed, the other half random, so clients that failed together do
  /// not all retry at the same instant.
  Duration _calculateBackoff(int retryCount) {
    final uncapped = retryInterval * (retryCount * retryCount);
    const maxBackoff = Duration(seconds: 30);
    final capped = uncapped > maxBackoff ? maxBackoff : uncapped;
    final half = capped.inMilliseconds ~/ 2;
    return Duration(milliseconds: half + _random.nextInt(half + 1));
  }
}
