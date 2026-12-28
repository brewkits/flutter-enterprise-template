#!/usr/bin/env dart

// ignore_for_file: avoid_print
/// Release guard: checks the `.env` that envied will compile into THIS build.
///
/// envied reads `packages/flutter_base_core/environment/.env` (written by
/// `tools/setup_env.sh`). The app takes its flavor from the `env=` key in that
/// file, not from the `--flavor` passed to `flutter build`, so a production
/// build made with a dev file runs as dev against the dev API. This check
/// stops that before the build starts.
///
/// Usage:
///   dart run tools/check_build_env.dart --flavor production
///   dart run tools/check_build_env.dart --flavor staging --file path/to/.env
///
/// Fails when:
///   - the file is missing
///   - `env` is not the expected flavor
///   - a required key is missing or empty, or (production and staging) still
///     a placeholder from `.env.example` (`..._here`, `example.com`)
///   - `apiUrl` is not https (production and staging)
library;

import 'dart:io';

const _defaultFile = 'packages/flutter_base_core/environment/.env';
const _flavors = ['dev', 'qc', 'staging', 'production', 'demo'];
const _alwaysRequired = ['env', 'apiUrl', 'appName'];
const _releaseRequired = [
  'xApiKey',
  'firebaseOptionAndroidApiKey',
  'firebaseOptionAndroidAppId',
  'firebaseOptionAndroidProjectId',
  'firebaseOptionIosApiKey',
  'firebaseOptionIosAppId',
  'firebaseOptionIosProjectId',
];

void main(List<String> args) {
  final flavor = _argValue(args, '--flavor');
  final path = _argValue(args, '--file') ?? _defaultFile;

  if (flavor == null || !_flavors.contains(flavor)) {
    print('❌  check:build-env — pass --flavor <${_flavors.join('|')}>.');
    exitCode = 2;
    return;
  }

  final problems = checkBuildEnv(
    flavor: flavor,
    file: File(path),
  );

  if (problems.isEmpty) {
    print('✅  check:build-env — $path is a valid "$flavor" environment.');
    return;
  }
  print('❌  check:build-env FAILED for "$flavor" ($path):');
  for (final p in problems) {
    print('  - $p');
  }
  exitCode = 1;
}

/// Returns a list of human-readable problems; empty when the file is usable.
/// Values are never printed, only key names.
List<String> checkBuildEnv({required String flavor, required File file}) {
  if (!file.existsSync()) {
    return ['file not found (run tools/setup_env.sh with ENV_FILE=...)'];
  }
  final values = _parseEnv(file.readAsStringSync());
  final isRelease = flavor == 'production' || flavor == 'staging';
  final problems = <String>[];

  final env = values['env'];
  if (env != flavor) {
    problems.add(
      'env is "${env ?? ''}", expected "$flavor" — the app would run as the '
      'wrong flavor',
    );
  }

  for (final key in [..._alwaysRequired, if (isRelease) ..._releaseRequired]) {
    final value = values[key];
    if (value == null || value.isEmpty) {
      problems.add('$key is missing or empty');
    } else if (isRelease && _isPlaceholder(value)) {
      problems.add('$key still has the placeholder from .env.example');
    }
  }

  final apiUrl = values['apiUrl'];
  if (isRelease && apiUrl != null && apiUrl.isNotEmpty) {
    final uri = Uri.tryParse(apiUrl);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      problems.add('apiUrl must be an https URL for $flavor');
    }
  }
  return problems;
}

bool _isPlaceholder(String value) =>
    value.endsWith('_here') || value.contains('example.com');

String? _argValue(List<String> args, String name) {
  for (var i = 0; i < args.length; i++) {
    if (args[i] == name && i + 1 < args.length) return args[i + 1];
    if (args[i].startsWith('$name=')) return args[i].substring(name.length + 1);
  }
  return null;
}

Map<String, String> _parseEnv(String content) {
  final result = <String, String>{};
  for (final line in content.split('\n')) {
    final trimmed = line.trim();
    if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
    final eqIndex = trimmed.indexOf('=');
    if (eqIndex < 0) continue;
    final key = trimmed.substring(0, eqIndex).trim();
    var value = trimmed.substring(eqIndex + 1).trim();
    if (value.length >= 2 &&
        ((value.startsWith('"') && value.endsWith('"')) ||
            (value.startsWith("'") && value.endsWith("'")))) {
      value = value.substring(1, value.length - 1);
    }
    result[key] = value;
  }
  return result;
}
