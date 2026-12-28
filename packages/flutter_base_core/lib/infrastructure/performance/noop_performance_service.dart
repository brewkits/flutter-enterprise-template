import 'package:core_domain/services/i_performance_service.dart';
import 'package:injectable/injectable.dart';

/// Records nothing: the base default when no performance integration is
/// added (`flutter_base_firebase` registers Firebase Performance).
@LazySingleton(as: IPerformanceService)
class NoopPerformanceService implements IPerformanceService {
  @override
  PerformanceTrace startTrace(String name) => const _NoopTrace();
}

class _NoopTrace implements PerformanceTrace {
  const _NoopTrace();

  @override
  void putAttribute(String key, String value) {}

  @override
  void incrementMetric(String name, int value) {}

  @override
  Future<void> stop() async {}
}
