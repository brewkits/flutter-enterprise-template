import 'package:integration_test/integration_test_driver.dart';

/// Writes what integration_test/performance_test.dart measured to
/// build/performance.json, for tools/measure_performance.sh.
Future<void> main() => integrationDriver(
  responseDataCallback: (data) => writeResponseData(data, testOutputFilename: 'performance'),
);
