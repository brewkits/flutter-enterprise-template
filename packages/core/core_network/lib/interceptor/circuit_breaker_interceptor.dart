import 'package:core_error/core_error.dart';
import 'package:dio/dio.dart';

/// States for the [CircuitBreakerInterceptor].
enum CircuitState {
  /// Normal operation: requests flow freely.
  closed,

  /// Failure threshold reached: all requests blocked immediately.
  open,

  /// Cooldown expired: allowing one request to probe if service is back.
  halfOpen,
}

/// Interceptor that implements a Circuit Breaker pattern.
///
/// It monitors server failures (5xx) and timeouts, once per
/// request however many times it is retried. If [failureThreshold] of them
/// happen in a row on a host (any answer from the server in between starts
/// the count again), the circuit is opened, and all subsequent requests
/// to that host are blocked for [resetTimeout] duration.
///
/// This prevents overwhelming a struggling backend and allows the app to fail-fast
/// and show appropriate UI (e.g. Service Unavailable) instead of hanging.
class CircuitBreakerInterceptor extends Interceptor {
  CircuitBreakerInterceptor({
    this.failureThreshold = 5,
    this.resetTimeout = const Duration(seconds: 30),
    this.probeTimeout = const Duration(seconds: 10),
  });

  final _states = <String, _CircuitBreakerState>{};
  
  /// Max number of hosts to track. If exceeded, the oldest host state is evicted.
  static const int _maxHosts = 50;

  /// Number of failures before opening the circuit.
  final int failureThreshold;

  /// Duration to wait in [CircuitState.open] before trying again.
  final Duration resetTimeout;

  /// Max time a half-open probe request may stay in flight before it's
  /// considered abandoned (e.g. cancelled, or the app was backgrounded) and
  /// a new probe is allowed through. Without this, a probe that never
  /// resolves would leave the circuit stuck in [CircuitState.halfOpen]
  /// forever, permanently blocking the host.
  final Duration probeTimeout;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final host = options.uri.host;
    
    // LRU logic: if host exists, remove and re-insert to mark as most recently used.
    var state = _states.remove(host);
    if (state == null) {
      if (_states.length >= _maxHosts) {
        // Evict the oldest entry (first item)
        _states.remove(_states.keys.first);
      }
      state = _CircuitBreakerState();
    }
    _states[host] = state;

    if (state.status == CircuitState.open) {
      if (DateTime.now().difference(state.lastFailureTime!) > resetTimeout) {
        state.status = CircuitState.halfOpen;
        state.isProbeInFlight = true;
        state.probeStartedAt = DateTime.now();
        // New probe generation: lets onResponse/onError tell this probe's
        // own outcome apart from a late-arriving, already-abandoned probe.
        state.probeGeneration++;
        options.extra['circuitProbeGeneration'] = state.probeGeneration;
        // Proceed with request to test if service is up
      } else {
        return _refuse(options, handler, host);
      }
    } else if (state.status == CircuitState.halfOpen) {
      final probeAbandoned = state.isProbeInFlight &&
          state.probeStartedAt != null &&
          DateTime.now().difference(state.probeStartedAt!) > probeTimeout;

      if (state.isProbeInFlight && !probeAbandoned) {
        return _refuse(options, handler, host);
      } else {
        state.isProbeInFlight = true;
        state.probeStartedAt = DateTime.now();
        state.probeGeneration++;
        options.extra['circuitProbeGeneration'] = state.probeGeneration;
      }
    }

    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    final host = response.requestOptions.uri.host;
    final state = _states[host];

    if (state != null && state.status == CircuitState.halfOpen) {
      if (_isCurrentProbe(state, response.requestOptions)) {
        state.reset();
      }
      // Else: a late response from an abandoned probe (or a request that
      // predates this half-open cycle entirely) — the circuit has already
      // moved on to a newer probe generation, so this outcome is stale and
      // must not mutate shared state. See probeGeneration's doc comment.
    } else if (state != null) {
      state.isProbeInFlight = false;
      // Consecutive failures open the circuit, not a total over the app's
      // life: without this, rare 5xx spread over hours opened it too.
      state.failureCount = 0;
    }

    handler.next(response);
  }

  /// Refuses a request while the circuit is open. The following error
  /// interceptors still run (`true`), so one that tracks the request — such
  /// as DedupInterceptor, which runs before this one — learns that it
  /// ended; Dio's default skips them.
  void _refuse(
    RequestOptions options,
    RequestInterceptorHandler handler,
    String host,
  ) {
    handler.reject(
      DioException(requestOptions: options, error: CircuitOpenException(host)),
      true,
    );
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    // Our own refusal: the server was never asked, so it says nothing about
    // its health.
    if (err.error is CircuitOpenException) {
      handler.next(err);
      return;
    }
    final host = err.requestOptions.uri.host;
    final state = _states[host];

    if (state != null) {
      if (state.status == CircuitState.halfOpen &&
          !_isCurrentProbe(state, err.requestOptions)) {
        // Stale probe outcome — ignore, same reasoning as onResponse above.
        handler.next(err);
        return;
      }

      if (_isServerError(err)) {
        // RetryInterceptor re-sends the same RequestOptions through this
        // interceptor, and each attempt's error also passes back through
        // every outer attempt. Without this mark, one failing request was
        // counted up to 4 times and the second one already opened the
        // circuit. A request (with all its retries) now counts once.
        if (err.requestOptions.extra[_countedKey] == true) {
          handler.next(err);
          return;
        }
        err.requestOptions.extra[_countedKey] = true;
        state.recordFailure();

        if (state.status == CircuitState.halfOpen) {
          state.status = CircuitState.open;
          state.lastFailureTime = DateTime.now();
        } else if (state.failureCount >= failureThreshold) {
          state.status = CircuitState.open;
          state.lastFailureTime = DateTime.now();
        }
      } else {
        // If it's a client error (e.g. 4xx) or other non-transient server error,
        // it means the service is reachable and responsive, so the probe succeeded
        // in terms of service connectivity! We should reset/close the circuit!
        if (state.status == CircuitState.halfOpen) {
          state.reset();
        } else if (err.response != null) {
          // The server answered (e.g. 404): it is up, so the run of
          // failures is broken. A connection error says nothing either way.
          state
            ..isProbeInFlight = false
            ..failureCount = 0;
        } else {
          state.isProbeInFlight = false;
        }
      }
    }

    handler.next(err);
  }

  /// Whether [requestOptions] belongs to the probe generation [state] is
  /// CURRENTLY evaluating — false for a request made before the half-open
  /// cycle began (no stamp) or for an already-superseded, abandoned probe
  /// (an older stamp).
  bool _isCurrentProbe(_CircuitBreakerState state, RequestOptions requestOptions) {
    final generation = requestOptions.extra['circuitProbeGeneration'] as int?;
    return generation == state.probeGeneration;
  }

  static const _countedKey = 'circuitFailureCounted';

  /// Failures that say the server is struggling: 5xx and timeouts. A
  /// `connectionError` (no route, DNS failure, connection refused by a dead
  /// network) means this device is offline, not that the server is down;
  /// counting those opened the circuit after a few offline requests and kept
  /// it open for 30 s after the network came back.
  bool _isServerError(DioException err) {
    if (err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.sendTimeout ||
        err.type == DioExceptionType.receiveTimeout) {
      return true;
    }
    final statusCode = err.response?.statusCode;
    return statusCode != null && statusCode >= 500;
  }
}

class _CircuitBreakerState {
  CircuitState status = CircuitState.closed;
  int failureCount = 0;
  DateTime? lastFailureTime;
  bool isProbeInFlight = false;
  DateTime? probeStartedAt;

  /// Incremented every time a new half-open probe is armed (fresh probe
  /// after resetTimeout, or a replacement for one abandoned past
  /// probeTimeout). Stamped onto each probe request's `options.extra` so a
  /// late response/error from an abandoned probe can be told apart from the
  /// probe currently being evaluated and ignored instead of corrupting
  /// shared circuit state — see `_isCurrentProbe`. Deliberately never reset
  /// to 0 (monotonic for the state's lifetime); it only needs to be unique
  /// per probe, not small.
  int probeGeneration = 0;

  void recordFailure() {
    failureCount++;
    lastFailureTime = DateTime.now();
    isProbeInFlight = false;
    probeStartedAt = null;
  }

  void reset() {
    status = CircuitState.closed;
    failureCount = 0;
    lastFailureTime = null;
    isProbeInFlight = false;
    probeStartedAt = null;
  }
}
