import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The base app ships without the example features; they live in
/// examples/packages and are added by examples/demo_app.
void main() {
  const examples = [
    'feature_partner_demo',
    'feature_pos',
    'feature_kitchen',
    'feature_cockpit',
  ];

  test('the base app does not depend on the example features', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    for (final name in examples) {
      expect(pubspec, isNot(contains('$name:')), reason: name);
    }
  });

  test('no base app source, generated DI included, imports an example feature', () {
    final offenders = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) {
          final text = f.readAsStringSync();
          return examples.any((name) => text.contains('package:$name/'));
        })
        .map((f) => f.path)
        .toList();

    expect(offenders, isEmpty);
  });
}
