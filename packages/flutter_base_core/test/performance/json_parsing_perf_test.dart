import 'package:flutter/foundation.dart' show compute;
import 'package:flutter_base_core/network/model/api_response.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('JSON Parsing Performance Audit', () {
    // Generate large JSON payload
    final largeJson = <String, dynamic>{
      'data': List.generate(
        1000,
        (i) => {
          'id': i,
          'name': 'Item $i',
          'description': 'Description for item $i' * 10,
          'status': 'active',
        },
      ),
      'error': null,
    };

    test('Sync vs Async parsing baseline', () async {
      final stopwatch = Stopwatch()..start();

      // Standard parsing
      final result1 = ApiResponse.fromJson(largeJson);
      final syncTime = stopwatch.elapsedMilliseconds;
      expect(result1.data, isNotNull);

      stopwatch.reset();

      // We simulate what compute() would do.
      // In a real device, this would be on another thread.
      final result2 = await compute(ApiResponse.fromJson, largeJson);
      final asyncTime = stopwatch.elapsedMilliseconds;

      expect(result2.data, isNotNull);
      expect(syncTime, isNotNull);
      expect(asyncTime, isNotNull);

      expect(
        syncTime,
        lessThan(5000),
        reason: 'Sync parse should complete in <5s',
      );
      expect(
        asyncTime,
        lessThan(5000),
        reason: 'Async parse should complete in <5s',
      );
    });
  });
}
