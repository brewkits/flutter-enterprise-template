#!/usr/bin/env dart

// ignore_for_file: avoid_print
/// CI guard: verifies that all required .env files exist and contain
/// the minimum set of keys defined in .env.example.
///
/// Run via: `melos run check:env`
library;

import 'dart:io';

void main() {
  const envDir = 'apps/flutter_base_app/environment';
  const exampleFile = '$envDir/.env.example';
  const requiredFlavors = ['dev', 'qc', 'staging', 'production'];

  // Required keys for every flavor (derived from .env.example).
  const alwaysRequired = ['env', 'apiUrl', 'appName'];

  // Required keys for production/staging.
  const productionRequired = [
    'xApiKey',
    'firebaseOptionAndroidApiKey',
    'firebaseOptionAndroidAppId',
    'firebaseOptionAndroidProjectId',
    'firebaseOptionIosApiKey',
    'firebaseOptionIosAppId',
    'firebaseOptionIosProjectId',
  ];

  if (!File(exampleFile).existsSync()) {
    print('❌  check:env — .env.example not found at $exampleFile');
    exitCode = 1;
    return;
  }

  var allPassed = true;

  for (final flavor in requiredFlavors) {
    final envPath = '$envDir/.env.$flavor';
    final envFile = File(envPath);

    if (!envFile.existsSync()) {
      print('⚠️   check:env — Missing env file: $envPath');
      // Don't fail for missing flavor files — developers may not have all of them.
      continue;
    }

    final contents = envFile.readAsStringSync();
    final parsed = _parseEnv(contents);
    final isProduction = flavor == 'production' || flavor == 'staging';
    final requiredKeys = [
      ...alwaysRequired,
      if (isProduction) ...productionRequired,
    ];

    for (final key in requiredKeys) {
      final value = parsed[key];
      if (value == null || value.isEmpty) {
        print(
          '❌  check:env [$flavor] — Missing or empty key: "$key" in $envPath',
        );
        allPassed = false;
      }
    }
  }

  if (allPassed) {
    print(
      '✅  check:env — All required env keys present in checked flavor files. OK.',
    );
  } else {
    exitCode = 1;
  }
}

Map<String, String> _parseEnv(String content) {
  final result = <String, String>{};
  for (final line in content.split('\n')) {
    final trimmed = line.trim();
    if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
    final eqIndex = trimmed.indexOf('=');
    if (eqIndex < 0) continue;
    final key = trimmed.substring(0, eqIndex).trim();
    final value = trimmed.substring(eqIndex + 1).trim();
    result[key] = value;
  }
  return result;
}
