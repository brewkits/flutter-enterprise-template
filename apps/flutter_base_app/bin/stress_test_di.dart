// ignore_for_file: avoid_print
import 'package:get_it/get_it.dart';

/// Performance Benchmarking for GetIt with 100+ Features.
///
/// This script simulates a large-scale project where each feature has its own DI.
void main() {
  final getIt = GetIt.instance;

  print('====================================================');
  print('🚀 STARTING DI STRESS TEST: 100 FEATURES SIMULATION');
  print('====================================================\n');

  // Round 1: eager singletons, created at once
  _runBenchmark(
    name: 'EAGER SINGLETON (registerSingleton)',
    count: 100,
    registrationMode: (i, featureName) {
      getIt.registerSingleton<FeatureService>(
        DummyService('Service $i in $featureName'),
        instanceName: 'feature_${i}_service',
      );
    },
  );

  getIt.reset();

  // Round 2: lazy singletons, created when first used
  _runBenchmark(
    name: 'LAZY SINGLETON (registerLazySingleton)',
    count: 100,
    registrationMode: (i, featureName) {
      getIt.registerLazySingleton<FeatureService>(
        () => DummyService('Service $i in $featureName'),
        instanceName: 'feature_${i}_service',
      );
    },
  );

  print('\n✅ STRESS TEST COMPLETED.');
}

void _runBenchmark({
  required String name,
  required int count,
  required void Function(int i, String featureName) registrationMode,
}) {
  final stopwatch = Stopwatch()..start();

  for (var f = 0; f < count; f++) {
    final featureName = 'Feature_$f';
    // Simulate 10 dependencies per feature
    for (var d = 0; d < 10; d++) {
      registrationMode(d, featureName);
    }
  }

  stopwatch.stop();
  final totalObjects = count * 10;

  print('📊 RESULTS FOR: $name');
  print('   - Simulated Features: $count');
  print('   - Total Objects Registered: $totalObjects');
  print('   - Memory Impact: Negligible (Dummy Objects)');
  print(
    '   - Initialization Time: ${stopwatch.elapsedMicroseconds} μs (${stopwatch.elapsedMilliseconds} ms)',
  );
  print('----------------------------------------------------');
}

abstract class FeatureService {}

class DummyService implements FeatureService {
  DummyService(this.name);
  final String name;
}
