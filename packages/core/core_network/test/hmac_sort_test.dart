import 'dart:convert';

import 'package:core_network/interceptor/hmac_interceptor.dart';
import 'package:glados/glados.dart';

void main() {
  final interceptor = HmacInterceptor();

  group('HmacInterceptor Property Tests', () {
    Glados(any.list(any.int)).test(
      'recursiveSort is deterministic regardless of map insertion order',
      (intList) {
        // Convert list of ints to a map with string keys to test sorting
        final originalMap = <String, dynamic>{};
        for (var i = 0; i < intList.length; i++) {
          originalMap['key_$i'] = intList[i];
        }

        // 1. Sort original map
        final sorted1 = interceptor.recursiveSort(originalMap);
        final json1 = jsonEncode(sorted1);

        // 2. Create a new map with shuffled key order
        final keys = originalMap.keys.toList()..shuffle();
        final shuffledMap = {for (final k in keys) k: originalMap[k]};

        final sorted2 = interceptor.recursiveSort(shuffledMap);
        final json2 = jsonEncode(sorted2);

        expect(
          json1,
          equals(json2),
          reason:
              'Sorting should produce identical JSON for different key orders',
        );
      },
    );

    Glados(any.int).test('Normalization handles double vs int consistency', (
      val,
    ) {
      final dVal = val.toDouble();
      final sorted =
          interceptor.recursiveSort({'key': dVal}) as Map<String, dynamic>;

      // Should normalize whole-number double to int to prevent 1.0 vs 1 mismatch
      expect(sorted['key'], isA<int>());
      expect(sorted['key'], equals(val));
    });

    test('Circular reference protection returns sentinel', () {
      final map = <String, dynamic>{'a': 1};
      map['b'] = map; // Circular

      final sorted = interceptor.recursiveSort(map) as Map<String, dynamic>;
      expect(sorted['b'], equals('[Circular]'));
    });

    test('the same object in two places is not a cycle', () {
      final address = {'city': 'HN'};
      expect(
        interceptor.recursiveSort({
          'billing': address,
          'shipping': address,
          'a': const <Object>[],
          'b': const <Object>[],
        }),
        {'a': <Object>[], 'b': <Object>[], 'billing': address, 'shipping': address},
      );
    });

    test('Depth limit protection returns sentinel', () {
      dynamic current = {'val': 1};
      for (var i = 0; i < 30; i++) {
        current = {'next': current};
      }

      final sorted = interceptor.recursiveSort(current) as Map<String, dynamic>;

      // Traverse down to check where it cuts off
      var item = sorted;
      for (var i = 0; i < 20; i++) {
        item = item['next'] as Map<String, dynamic>;
      }
      expect(item['next'], equals('[MAX_DEPTH]'));
    });
  });
}
