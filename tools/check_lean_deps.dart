// ignore_for_file: avoid_print
/// Fails when the base, or an app that adds no integration, depends on a
/// package that belongs in an optional integration (Firebase, Sentry,
/// device security), directly or through another package.
///
///   dart run tools/check_lean_deps.dart     (from the repository root)
library;

import 'dart:convert';
import 'dart:io';

/// Packages that must stay lean, and the name prefixes they must not reach.
const _lean = ['flutter_base_runtime', 'blank_app'];
const _heavy = [
  'firebase_',
  'sentry',
  'freerasp',
  'safe_device',
  'app_device_integrity',
  'flutter_jailbreak_detection',
  'flutter_local_notifications',
  'graphql',
  'google_sign_in',
  'sign_in_with_apple',
  'in_app_purchase',
];

void main() {
  final result = Process.runSync('dart', [
    'pub',
    'deps',
    '--json',
  ], workingDirectory: 'examples/blank_app');
  if (result.exitCode != 0) {
    stderr.write(result.stderr);
    exit(result.exitCode);
  }
  final json = jsonDecode(result.stdout as String) as Map<String, dynamic>;
  final graph = {
    for (final p in (json['packages'] as List).cast<Map<String, dynamic>>())
      p['name'] as String: (p['dependencies'] as List).cast<String>(),
  };

  var failed = false;
  for (final root in _lean) {
    final reached = <String>{};
    final pending = [root];
    while (pending.isNotEmpty) {
      final name = pending.removeLast();
      if (!reached.add(name)) continue;
      pending.addAll(graph[name] ?? const []);
    }
    final heavy = reached.where((n) => _heavy.any(n.startsWith)).toList()
      ..sort();
    if (heavy.isEmpty) {
      print(
        '✅ $root: ${reached.length} packages, none from an optional integration.',
      );
    } else {
      failed = true;
      print(
        '❌ $root reaches ${heavy.join(', ')}. Move that code into an integration package.',
      );
    }
  }
  if (failed) exit(1);
}
