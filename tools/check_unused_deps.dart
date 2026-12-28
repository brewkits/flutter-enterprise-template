// ignore_for_file: avoid_print
/// Fails when a package lists a dependency under `dependencies:` that no file
/// in its `lib/` or `bin/` imports (a dependency used only by tests belongs
/// under `dev_dependencies:`), and when `lib/` or `bin/` imports a package
/// that `dependencies:` does not list. The second compiles inside the pub
/// workspace, which resolves every member's dependencies together, but breaks
/// for an app in another repository that depends on the package by tag.
///
///   dart run tools/check_unused_deps.dart     (from the repository root)
library;

import 'dart:io';

/// Dependencies that are used without a `package:` import.
const _implicit = {
  'flutter',
  'flutter_localizations', // through the generated localizations
  'intl',
  'meta',
  'sqlite3', // brings the native SQLite library
  'flutter_web_plugins',
  'cupertino_icons',
};

void main() {
  final root = Directory.current;
  final problems = <String>[];
  final missing = <String>[];
  for (final pubspec in _pubspecs(root)) {
    final dir = pubspec.parent;
    final names = dependencyNames(pubspec.readAsStringSync());
    final source = StringBuffer();
    for (final sub in ['lib', 'bin']) {
      final d = Directory('${dir.path}/$sub');
      if (!d.existsSync()) continue;
      for (final f in d.listSync(recursive: true).whereType<File>()) {
        // flutter_base_ui's Widgetbook catalog lives in lib/widgetbook/ and
        // uses dev dependencies; nothing in the library imports it.
        if (f.path.contains('/lib/widgetbook/')) continue;
        if (f.path.endsWith('.dart')) source.write(f.readAsStringSync());
      }
    }
    final text = source.toString();
    final unused = names.where(
      (n) => !_implicit.contains(n) && !text.contains('package:$n/'),
    );
    final relative = dir.path.substring(root.path.length + 1);
    problems.addAll(unused.map((n) => '$relative: $n'));
    final self = RegExp(r'^name:\s*(\S+)', multiLine: true).firstMatch(pubspec.readAsStringSync())?.group(1);
    final imported = RegExp(r'''^\s*(?:import|export)\s+['"]package:([a-z0-9_]+)/''', multiLine: true)
        .allMatches(text)
        .map((m) => m.group(1)!)
        .toSet();
    final undeclared = imported.where((n) => n != self && !names.contains(n)).toList()..sort();
    missing.addAll(undeclared.map((n) => '$relative: $n'));
  }
  if (problems.isEmpty && missing.isEmpty) {
    print('✅ Every listed dependency is imported, and every import is listed.');
    return;
  }
  if (problems.isNotEmpty) {
    print('These dependencies are listed but not imported in lib/ or bin/.');
    print('Remove them, or move test-only ones to dev_dependencies:');
    problems.forEach(print);
  }
  if (missing.isNotEmpty) {
    print('These packages are imported in lib/ or bin/ but not listed under dependencies:');
    missing.forEach(print);
  }
  exit(1);
}

/// The names under `dependencies:` (not `dev_dependencies:`).
List<String> dependencyNames(String pubspec) {
  final names = <String>[];
  var inDependencies = false;
  for (final line in pubspec.split('\n')) {
    if (line.trimRight() == 'dependencies:') {
      inDependencies = true;
      continue;
    }
    if (line.isNotEmpty && !line.startsWith(' ') && !line.startsWith('#')) {
      inDependencies = false;
    }
    final match = RegExp('^  ([a-z0-9_]+):').firstMatch(line);
    if (inDependencies && match != null) names.add(match.group(1)!);
  }
  return names;
}

/// The pubspecs of the workspace members listed in the root pubspec.
Iterable<File> _pubspecs(Directory root) sync* {
  var inWorkspace = false;
  for (final line in File('${root.path}/pubspec.yaml').readAsLinesSync()) {
    if (line == 'workspace:') {
      inWorkspace = true;
      continue;
    }
    if (line.isNotEmpty && !line.startsWith(' ')) inWorkspace = false;
    final match = RegExp(r'^  - (\S+)').firstMatch(line);
    if (inWorkspace && match != null) {
      final file = File('${root.path}/${match.group(1)}/pubspec.yaml');
      if (file.existsSync()) yield file;
    }
  }
}
