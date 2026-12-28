#!/usr/bin/env dart

// ignore_for_file: avoid_print
/// Interactive tool to bump the app version in apps/flutter_base_app/pubspec.yaml.
///
/// Run via: `melos run bump:version`
/// Usage:   `dart run tools/bump_version.dart [--major|--minor|--patch] [--build <n>]`
library;

import 'dart:io';

void main(List<String> args) {
  const pubspecPath = 'apps/flutter_base_app/pubspec.yaml';
  final pubspecFile = File(pubspecPath);

  if (!pubspecFile.existsSync()) {
    print('❌  bump:version — pubspec.yaml not found at $pubspecPath');
    exitCode = 1;
    return;
  }

  final content = pubspecFile.readAsStringSync();
  final versionMatch = RegExp(
    r'^version:\s+(\d+\.\d+\.\d+)\+(\d+)',
    multiLine: true,
  ).firstMatch(content);

  if (versionMatch == null) {
    print('❌  bump:version — Could not parse version from $pubspecPath');
    exitCode = 1;
    return;
  }

  final versionStr = versionMatch.group(1)!;
  final buildStr = versionMatch.group(2)!;
  final parts = versionStr.split('.').map(int.parse).toList();
  var buildNumber = int.parse(buildStr);

  var major = parts[0];
  var minor = parts[1];
  var patch = parts[2];

  if (args.contains('--major')) {
    major++;
    minor = 0;
    patch = 0;
  } else if (args.contains('--minor')) {
    minor++;
    patch = 0;
  } else if (args.contains('--patch')) {
    patch++;
  } else {
    // Default: bump patch
    patch++;
  }

  final buildIdx = args.indexOf('--build');
  if (buildIdx >= 0 && buildIdx + 1 < args.length) {
    buildNumber = int.parse(args[buildIdx + 1]);
  } else {
    buildNumber++;
  }

  final newVersion = '$major.$minor.$patch+$buildNumber';
  final oldVersion = '${versionMatch.group(1)}+${versionMatch.group(2)}';
  final updatedContent = content.replaceFirst(
    'version: $oldVersion',
    'version: $newVersion',
  );

  pubspecFile.writeAsStringSync(updatedContent);
  print('✅  bump:version — $oldVersion → $newVersion');
}
