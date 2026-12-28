/// Exception thrown when a request is blocked by a Circuit Breaker.
class CircuitOpenException implements Exception {
  CircuitOpenException(this.host);

  final String host;

  @override
  String toString() =>
      'Circuit breaker is OPEN for $host. Service is temporarily unavailable.';
}
