// ignore_for_file: avoid_print
/// Fails when a package the workspace uses has a licence that is not on the
/// list below, or none that can be recognised: an app that ships it takes on
/// its terms.
///
///   dart run tools/check_licenses.dart
///
/// Reads the licence file of every package in .dart_tool/package_config.json,
/// so run `flutter pub get` first. The names come from the text of the file;
/// this is not legal advice.
library;

import 'dart:convert';
import 'dart:io';

/// Licences that ask an app for no more than a notice, which Flutter's
/// licence page gives.
const _allowed = {'MIT', 'BSD', 'Apache-2.0'};

/// Packages with another licence, and why each is fine.
const _exceptions = {
  'dbus': 'MPL-2.0: only a change to its own files must be published; Linux only',
  'gtk': 'MPL-2.0: as dbus',
  'nm': 'MPL-2.0: as dbus',
};

/// The licence named by [text]. The title decides before the body: the MPL
/// names the GPL and AGPL in its body.
String licenseOf(String text) {
  final all = text.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  final title = all.substring(0, all.length < 400 ? all.length : 400);
  for (final (name, words) in [
    ('MPL-2.0', 'mozilla public license'),
    ('AGPL', 'affero general public license'),
    ('LGPL', 'lesser general public license'),
    ('GPL', 'gnu general public license'),
    ('Apache-2.0', 'apache license'),
  ]) {
    if (title.contains(words)) return name;
  }
  // A copyleft text further down, after a permissive one, still counts.
  if (all.contains('general public license')) return 'GPL family';
  if (all.contains('redistribution and use in source and binary forms')) return 'BSD';
  if (all.contains('permission is hereby granted, free of charge')) return 'MIT';
  if (all.contains('apache license')) return 'Apache-2.0';
  return 'not recognised';
}

void main() {
  final config = File('.dart_tool/package_config.json');
  if (!config.existsSync()) {
    print('❌  check:licenses — run flutter pub get first.');
    exit(1);
  }
  final base = config.absolute.uri;
  final counts = <String, int>{};
  final refused = <String>[];
  final packages = (jsonDecode(config.readAsStringSync()) as Map<String, dynamic>)['packages'] as List<dynamic>;
  for (final package in packages.cast<Map<String, dynamic>>()) {
    final name = package['name'] as String;
    final root = Directory.fromUri(base.resolve('${package['rootUri']}'));
    // The workspace's own packages and the Flutter SDK are not in the cache.
    if (!root.path.contains('/hosted/') && !root.path.contains('/git/')) continue;
    final file = root
        .listSync()
        .whereType<File>()
        .where((f) => RegExp('^(licen[cs]e|copying)', caseSensitive: false).hasMatch(f.uri.pathSegments.last))
        .firstOrNull;
    final license = file == null
        ? 'no licence file'
        : licenseOf(utf8.decode(file.readAsBytesSync(), allowMalformed: true));
    counts[license] = (counts[license] ?? 0) + 1;
    if (!_allowed.contains(license) && !_exceptions.containsKey(name)) refused.add('$name: $license');
  }
  if (counts.isEmpty) {
    print('❌  check:licenses — found no packages.');
    exit(1);
  }
  final summary = counts.entries.map((e) => '${e.value} ${e.key}').join(', ');
  if (refused.isNotEmpty) {
    print('❌  check:licenses — $summary. Not allowed:');
    print(refused.map((r) => '    $r').join('\n'));
    print('    Use another package, or add it to _exceptions with the reason.');
    exit(1);
  }
  print('✅  check:licenses — $summary.');
}
