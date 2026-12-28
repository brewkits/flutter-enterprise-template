#!/usr/bin/env dart

// ignore_for_file: avoid_print
/// Coverage gate: merges every package's `coverage/lcov.info`, leaves out
/// generated code, and fails when hand-written line coverage is below the
/// floor.
///
/// Run `melos run ci:test` first (it writes the lcov files), then
/// `melos run check:coverage`. Options:
///   --min <percent>   the floor (default 60)
///   --min-in <path>=<percent>   a floor of its own for the files under
///                     <path>; may be given more than once
///   --by-package      also print each package's coverage
///   --out <file>      write the merged, filtered lcov (for Codecov)
///
/// Paths are made workspace-relative before merging: `flutter test
/// --coverage` writes a package's own files as `lib/...` but files of a
/// package it depends on as `packages/<pkg>/lib/...` or `../<pkg>/lib/...`,
/// and the spellings would otherwise count as different files. A line counts as covered when
/// any package's tests hit it.
library;

import 'dart:io';

const _generated = [
  '.g.dart',
  '.freezed.dart',
  '.config.dart',
  '.gr.dart',
  '.module.dart',
];

/// Drift reads table declarations when it generates code; nothing runs them.
bool _isGenerated(String path) =>
    path.contains('/database/tables/') ||
    _generated.any(path.endsWith) || path.contains('/l10n/') || path.contains('/generated/');

void main(List<String> args) {
  var floor = 60.0;
  final minIndex = args.indexOf('--min');
  if (minIndex >= 0 && minIndex + 1 < args.length) floor = double.parse(args[minIndex + 1]);
  final outIndex = args.indexOf('--out');
  final out = outIndex >= 0 && outIndex + 1 < args.length ? args[outIndex + 1] : null;
  final byPackage = args.contains('--by-package');

  final files = Directory('.')
      .listSync(recursive: true, followLinks: false)
      .whereType<File>()
      .where((f) => f.path.endsWith('/coverage/lcov.info') && !f.path.contains('/.dart_tool/'))
      // ci:test writes one per package. One in the root is left over from
      // something else, and its line numbers belong to older sources.
      .where((f) => f.path != './coverage/lcov.info')
      .toList();
  if (files.isEmpty) {
    print('❌  check:coverage — no coverage/lcov.info found. Run `melos run ci:test` first.');
    exitCode = 1;
    return;
  }

  // file → line → hits (max over packages)
  final hits = <String, Map<int, int>>{};
  for (final file in files) {
    final pkg = file.parent.parent.path.replaceFirst(RegExp(r'^\./'), '');
    String? current;
    for (final line in file.readAsLinesSync()) {
      if (line.startsWith('SF:')) {
        var path = line.substring(3);
        if (path.startsWith('lib/') || path.startsWith('../')) path = Uri.parse('$pkg/$path').normalizePath().path;
        if (path.startsWith('/')) {
          final root = Directory.current.path;
          path = path.startsWith('$root/') ? path.substring(root.length + 1) : path;
        }
        current = _isGenerated(path) ? null : path;
      } else if (line.startsWith('DA:') && current != null) {
        final parts = line.substring(3).split(',');
        final n = int.parse(parts[0]);
        final h = int.parse(parts[1]);
        final lines = hits.putIfAbsent(current, () => <int, int>{});
        final before = lines[n] ?? 0;
        if (h > before || !lines.containsKey(n)) lines[n] = h > before ? h : before;
      } else if (line == 'end_of_record') {
        current = null;
      }
    }
  }

  var found = 0;
  var covered = 0;
  final perPackage = <String, List<int>>{};
  for (final entry in hits.entries) {
    final f = entry.value.length;
    final c = entry.value.values.where((h) => h > 0).length;
    found += f;
    covered += c;
    final pkg = entry.key.split('/lib/').first;
    final totals = perPackage.putIfAbsent(pkg, () => [0, 0]);
    totals[0] += f;
    totals[1] += c;
  }

  if (out != null) {
    final buffer = StringBuffer();
    for (final entry in hits.entries) {
      buffer.writeln('SF:${entry.key}');
      final lines = entry.value.keys.toList()..sort();
      for (final n in lines) {
        buffer.writeln('DA:$n,${entry.value[n]}');
      }
      buffer
        ..writeln('LF:${entry.value.length}')
        ..writeln('LH:${entry.value.values.where((h) => h > 0).length}')
        ..writeln('end_of_record');
    }
    File(out).writeAsStringSync(buffer.toString());
  }

  if (byPackage) {
    final names = perPackage.keys.toList()..sort();
    for (final name in names) {
      final t = perPackage[name]!;
      print('  ${(100 * t[1] / t[0]).toStringAsFixed(1).padLeft(5)}%  ${t[1]}/${t[0]}  $name');
    }
  }

  var failed = false;
  for (var i = 0; i + 1 < args.length; i++) {
    if (args[i] != '--min-in') continue;
    final split = args[i + 1].lastIndexOf('=');
    final path = args[i + 1].substring(0, split);
    final min = double.parse(args[i + 1].substring(split + 1));
    final lines = [
      for (final e in hits.entries)
        if (e.key.startsWith('$path/')) ...e.value.values,
    ];
    final part = lines.isEmpty ? 0.0 : 100 * lines.where((h) => h > 0).length / lines.length;
    final ok = part >= min;
    failed |= !ok;
    print('${ok ? '✅' : '❌'}  $path: ${part.toStringAsFixed(1)}%, floor $min%');
  }
  if (failed) exitCode = 1;

  final percent = found == 0 ? 0.0 : 100 * covered / found;
  final text = percent.toStringAsFixed(1);
  if (percent < floor) {
    print('❌  check:coverage — hand-written line coverage $text% ($covered/$found) is below the $floor% floor.');
    exitCode = 1;
    return;
  }
  print('✅  check:coverage — hand-written line coverage $text% ($covered/$found), floor $floor%.');
}
