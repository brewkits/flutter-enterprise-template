import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// core_domain holds plain domain types shared across every layer (and with
/// non-Flutter Dart code such as tools and the mock server), so its library
/// code must not depend on Flutter. Tests may still use flutter_test.
void main() {
  test('lib/ does not import Flutter', () {
    final offenders = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) => f.readAsStringSync().contains("import 'package:flutter/"))
        .map((f) => f.path)
        .toList();

    expect(offenders, isEmpty);
  });

  test('pubspec has no Flutter dependency outside dev_dependencies', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final dependencies = pubspec.split('dev_dependencies:').first;

    expect(dependencies, isNot(contains('sdk: flutter')));
  });
}
