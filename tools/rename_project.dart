#!/usr/bin/env dart

// ignore_for_file: avoid_print
/// Gives a project created from this template its own identifier and name.
///
///   dart run tools/rename_project.dart --id com.acme.shop --name "Acme Shop"
///
/// Updates the Android application id and namespace, the iOS bundle ids, the
/// display names and the placeholder Firebase configs. Dart package names are
/// left alone. Run it once, from the repository root, on a clean working tree.
library;

import 'dart:io';

const _oldId = 'com.flutter.base.project';
const _oldTestId = 'com.example.baseFlutter';
const _app = 'apps/flutter_base_app';
const _kotlin = '$_app/android/app/src/main/kotlin';

void main(List<String> args) {
  final id = _option(args, '--id');
  final name = _option(args, '--name');

  // Valid on both platforms: Android rejects hyphens, Apple rejects
  // underscores.
  final validId = RegExp(r'^[a-z][a-z0-9]*(\.[a-z][a-z0-9]*){1,}$');
  if (id == null || !validId.hasMatch(id)) {
    _fail('--id must look like com.company.app (lowercase letters and digits)');
  }
  if (name == null || !RegExp(r'^[\p{L}\p{N} ._-]+$', unicode: true).hasMatch(name)) {
    _fail('--name may contain letters, digits, spaces, ".", "_" and "-"');
  }

  final activity = File('$_kotlin/${_oldId.replaceAll('.', '/')}/MainActivity.kt');
  if (!activity.existsSync()) {
    _fail('${activity.path} not found: already renamed, or wrong directory?');
  }

  final ids = {_oldId: id, _oldTestId: id};
  _edit('$_app/android/app/build.gradle.kts', {
    ...ids,
    '"app_name", "Flutter Base Project': '"app_name", "$name',
    '"app_name", "Flutter Base': '"app_name", "$name',
  });
  _edit('$_app/ios/Runner.xcodeproj/project.pbxproj', ids);
  _edit('$_app/android/app/google-services.json.example', ids);
  _edit('$_app/ios/Runner/GoogleService-Info.plist.example', ids);
  _edit('$_app/environment/.env.example', {
    'appName=BaseFlutter': 'appName=$name',
  });
  _renameDisplayNames('$_app/ios/Runner.xcodeproj/project.pbxproj', name);

  // The Kotlin package directory has to follow the namespace.
  final target = File('$_kotlin/${id.replaceAll('.', '/')}/MainActivity.kt');
  target.parent.createSync(recursive: true);
  target.writeAsStringSync(activity.readAsStringSync().replaceFirst(
    'package $_oldId',
    'package $id',
  ));
  activity.deleteSync();
  var dir = activity.parent;
  while (dir.path != _kotlin && dir.listSync().isEmpty) {
    dir.deleteSync();
    dir = dir.parent;
  }

  print('Renamed to "$name" ($id). Still to do by hand:');
  print('  - add your google-services.json and GoogleService-Info.plist');
  print('  - select your Apple team and provisioning profiles in Xcode');
  print('  - replace the example.com deep-link domain and the launcher icons');
}

String? _option(List<String> args, String flag) {
  final i = args.indexOf(flag);
  return i >= 0 && i + 1 < args.length ? args[i + 1] : null;
}

void _edit(String path, Map<String, String> replacements) {
  final file = File(path);
  var text = file.readAsStringSync();
  replacements.forEach((from, to) => text = text.replaceAll(from, to));
  file.writeAsStringSync(text);
}

/// Keeps the per-flavor suffix, e.g. "… [QC]".
void _renameDisplayNames(String path, String name) {
  final file = File(path);
  final line = RegExp(r'APP_DISPLAY_NAME = "?([^";]*)"?;');
  file.writeAsStringSync(
    file.readAsStringSync().replaceAllMapped(line, (match) {
      final suffix = RegExp(r'\s*\[[^\]]*\]$').stringMatch(match[1]!) ?? '';
      return 'APP_DISPLAY_NAME = "$name$suffix";';
    }),
  );
}

Never _fail(String message) {
  stderr.writeln('rename_project: $message');
  exit(64);
}
