import 'dart:io';

import 'package:flutter_base_mock_server/mock_server.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

/// The OpenAPI document and the server's route table must describe the same
/// surface, otherwise clients generated/validated from one break on the other.
void main() {
  final doc = loadYaml(File('openapi.yaml').readAsStringSync()) as YamlMap;
  final paths = doc['paths'] as YamlMap;

  final documented = <String>{
    for (final path in paths.keys)
      for (final method in (paths[path] as YamlMap).keys)
        '${(method as String).toUpperCase()} $path',
  };
  final implemented = kApiRoutes.map((r) => r.id).toSet();

  test('every documented operation is implemented', () {
    expect(documented.difference(implemented), isEmpty);
  });

  test('every implemented operation is documented', () {
    expect(implemented.difference(documented), isEmpty);
  });

  test('mutating operations document the idempotency header', () {
    final transfer = (paths['/v1/transfers'] as YamlMap)['post'] as YamlMap;
    final params = (transfer['parameters'] as YamlList).cast<YamlMap>();
    expect(params.map((p) => p['name']), contains('X-Idempotency-Key'));
  });

  test('all money amounts are integer minor units', () {
    final schemas = (doc['components'] as YamlMap)['schemas'] as YamlMap;
    for (final name in ['TransferRequest', 'Transfer']) {
      final amount = ((schemas[name] as YamlMap)['properties'] as YamlMap)['amount_minor'] as YamlMap;
      expect(amount['type'], 'integer', reason: name);
    }
  });
}
