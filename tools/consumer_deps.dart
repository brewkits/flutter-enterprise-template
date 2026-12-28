#!/usr/bin/env dart

// ignore_for_file: avoid_print
/// Prints the pubspec blocks an app in **another repository** needs to use
/// flutter_base packages at a release tag.
///
///   dart run tools/consumer_deps.dart --ref flutter_base-v1.0.0 flutter_base_runtime flutter_base_firebase
///
/// Inside this workspace the packages depend on each other as `name: any`,
/// which the workspace resolves locally. Outside it, `any` would be looked up
/// on pub.dev, where `flutter_base_core` and `flutter_base_ui` are names of
/// unrelated packages, so every flutter_base package the app reaches must be
/// pinned to this repository with `dependency_overrides`. This tool walks the
/// dependency graph from the packages named and prints both blocks, and the
/// SQLite build option the encrypted database needs.
library;

import 'dart:io';

const _url = 'https://github.com/brewkits/flutter-enterprise-template';

void main(List<String> args) {
  final refIndex = args.indexOf('--ref');
  if (refIndex < 0 || refIndex + 1 >= args.length) {
    print('Usage: dart run tools/consumer_deps.dart --ref <tag> <package> [<package> ...]');
    exitCode = 64;
    return;
  }
  final ref = args[refIndex + 1];
  final wanted = [
    for (var i = 0; i < args.length; i++)
      if (i != refIndex && i != refIndex + 1 && !args[i].startsWith('--')) args[i],
  ];
  if (wanted.isEmpty) wanted.add('flutter_base_runtime');

  // name → (path, internal dependencies)
  final packages = <String, (String, List<String>)>{};
  final pubspecs = Directory('packages')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('/pubspec.yaml') && !f.path.contains('/.dart_tool/'));
  final raw = {for (final f in pubspecs) f: f.readAsStringSync()};
  final names = {
    for (final e in raw.entries)
      RegExp(r'^name:\s*(\S+)', multiLine: true).firstMatch(e.value)!.group(1)!: e.key.parent.path,
  };
  for (final e in raw.entries) {
    final name = RegExp(r'^name:\s*(\S+)', multiLine: true).firstMatch(e.value)!.group(1)!;
    final deps = RegExp(r'^dependencies:\n((?:[ \t].*\n|\n)*)', multiLine: true).firstMatch(e.value)?.group(1) ?? '';
    final internal = RegExp(r'^  ([a-z0-9_]+):', multiLine: true)
        .allMatches(deps)
        .map((m) => m.group(1)!)
        .where(names.containsKey)
        .toList();
    packages[name] = (e.key.parent.path, internal);
  }

  for (final name in wanted) {
    if (!packages.containsKey(name)) {
      print('Unknown package: $name. Known: ${(packages.keys.toList()..sort()).join(', ')}');
      exitCode = 64;
      return;
    }
  }
  final closure = <String>{};
  void visit(String name) {
    if (!closure.add(name)) return;
    packages[name]!.$2.forEach(visit);
  }
  wanted.forEach(visit);

  String git(String name) => '''
  $name:
    git:
      url: $_url
      path: ${packages[name]!.$1}
      ref: $ref''';

  print('dependencies:');
  for (final name in wanted) {
    print(git(name));
  }
  print('');
  print('# Every flutter_base package reached, pinned to the same tag. Without');
  print('# these, pub looks the `any` dependencies up on pub.dev.');
  print('dependency_overrides:');
  for (final name in (closure.toList()..sort())) {
    print(git(name));
  }
  if (closure.contains('flutter_base_core')) {
    print('');
    print('# Read from the root pubspec of the app only. Without it SQLite is built');
    print('# without encryption, and the base refuses to open its database.');
    print('hooks:');
    print('  user_defines:');
    print('    sqlite3:');
    print('      source: sqlite3mc');
  }
}
