#!/usr/bin/env dart

// ignore_for_file: avoid_print
/// Creates a feature package from a brick in `tools/bricks/` and adds it to
/// the pub workspace. Mason is not needed: the bricks' `{{feature_name.x()}}`
/// tags are filled in here.
///
///   dart run tools/create_feature.dart --name user_profile
///   dart run tools/create_feature.dart --name about_us --template feature_simple
///   dart run tools/create_feature.dart --name orders --app examples/blank_app
///
/// Options:
///   --name       snake_case feature name (asked for when left out)
///   --template   `feature` (all layers, default) or `feature_simple` (UI only)
///   --dir        where the package goes (default `packages/features`)
///   --app        an app folder whose pubspec gets the new package as a
///                dependency; the script prints the AppExtensions lines to add
///   --no-gen     skip `pub get` and code generation
///
/// The base app (`apps/flutter_base_app`) is never edited: an app adds the
/// feature through `AppExtensions` (see README, "Building your app on the
/// base").
library;

import 'dart:io';

const _templates = ['feature', 'feature_simple'];

Future<void> main(List<String> args) async {
  final options = _parse(args);
  var name = options['name'];
  if (name == null) {
    stdout.write('Feature name (snake_case, e.g. user_profile): ');
    name = stdin.readLineSync()?.trim();
  }
  if (name == null || !isValidFeatureName(name)) {
    _fail(
      'the name must be snake_case: lowercase letters, digits and "_", starting with a letter',
    );
  }
  final template = options['template'] ?? 'feature';
  if (!_templates.contains(template)) {
    _fail('--template must be one of ${_templates.join(', ')}');
  }

  final root = Directory.current;
  final brick = Directory('${root.path}/tools/bricks/$template/__brick__');
  if (!brick.existsSync()) {
    _fail('run this from the repository root (${brick.path} not found)');
  }

  final parent = options['dir'] ?? 'packages/features';
  final packageDir = '$parent/feature_$name';
  if (Directory('${root.path}/$packageDir').existsSync()) {
    _fail('$packageDir already exists');
  }

  final written = renderBrick(brick, Directory('${root.path}/$parent'), name);
  print('Created $packageDir (${written.length} files)');

  final pubspec = File('${root.path}/pubspec.yaml');
  pubspec.writeAsStringSync(
    addToWorkspace(pubspec.readAsStringSync(), packageDir),
  );
  print('Added $packageDir to the workspace in pubspec.yaml');

  final app = options['app'];
  if (app != null) {
    final appPubspec = File('${root.path}/$app/pubspec.yaml');
    if (!appPubspec.existsSync()) _fail('$app/pubspec.yaml not found');
    appPubspec.writeAsStringSync(
      addDependency(appPubspec.readAsStringSync(), 'feature_$name'),
    );
    print('Added feature_$name to $app/pubspec.yaml');
  }

  if (!options.containsKey('no-gen')) {
    await _run('dart', ['pub', 'get']);
    if (template == 'feature') {
      // build_runner treats the pub workspace as one build: running it in
      // one package, or with --build-filter, deletes every other package's
      // generated files. So it always runs over the whole workspace.
      await _run('dart', [
        'run',
        'build_runner',
        'build',
        '--workspace',
        '--delete-conflicting-outputs',
      ]);
    }
  }

  print("\nAdd it to your app's AppExtensions:\n");
  print(usageSnippet(name, template));
  print('\nThen run `melos run api:update` and commit api/ (the public API snapshot).');
}

/// snake_case, starting with a letter.
bool isValidFeatureName(String name) =>
    RegExp(r'^[a-z][a-z0-9]*(_[a-z0-9]+)*$').hasMatch(name);

/// Fills in the brick's `{{feature_name}}` (or, for an app, `{{app_name}}`)
/// tags, in file contents and paths.
String fillTags(String text, String name) => text.replaceAllMapped(
  RegExp(r'\{\{\s*(?:feature|app)_name(?:\.(\w+)\(\))?\s*\}\}'),
  (m) => switch (m.group(1)) {
    null || 'snakeCase' => name,
    'pascalCase' => _pascal(name),
    'camelCase' => _camel(name),
    'paramCase' => name.replaceAll('_', '-'),
    'titleCase' => name.split('_').map(_capitalize).join(' '),
    final other => throw ArgumentError('Unknown case $other in a brick tag'),
  },
);

/// Writes every file of [brick] under [target], tags filled in. Returns the
/// paths written.
List<String> renderBrick(Directory brick, Directory target, String name) {
  final written = <String>[];
  for (final entity in brick.listSync(recursive: true)) {
    if (entity is! File) continue;
    final relative = entity.path.substring(brick.path.length + 1);
    final out = File('${target.path}/${fillTags(relative, name)}');
    out.parent.createSync(recursive: true);
    out.writeAsStringSync(fillTags(entity.readAsStringSync(), name));
    written.add(out.path);
  }
  return written;
}

/// Adds [packageDir] to the `workspace:` list of the root pubspec, after the
/// last entry of the same folder (or at the end of the list).
String addToWorkspace(String pubspec, String packageDir) {
  final lines = pubspec.split('\n');
  final start = lines.indexOf('workspace:');
  if (start < 0) {
    throw const FormatException('No workspace: list in pubspec.yaml');
  }
  final entry = '  - $packageDir';
  var end = start + 1;
  var lastSameFolder = -1;
  final folder = packageDir.substring(0, packageDir.lastIndexOf('/') + 1);
  while (end < lines.length &&
      (lines[end].startsWith('  - ') || lines[end].startsWith('  #'))) {
    if (lines[end] == entry) return pubspec;
    if (lines[end].startsWith('  - $folder')) lastSameFolder = end;
    end++;
  }
  lines.insert(lastSameFolder >= 0 ? lastSameFolder + 1 : end, entry);
  return lines.join('\n');
}

/// Adds `package: any` under `dependencies:` of an app's pubspec.
String addDependency(String pubspec, String package) {
  if (RegExp('^  $package:', multiLine: true).hasMatch(pubspec)) return pubspec;
  final lines = pubspec.split('\n');
  final start = lines.indexOf('dependencies:');
  if (start < 0) throw const FormatException('No dependencies: section');
  lines.insert(start + 1, '  $package: any');
  return lines.join('\n');
}

/// The lines an app adds to its AppExtensions for the new feature.
String usageSnippet(String name, String template) {
  final buffer = StringBuffer(
    "import 'package:feature_$name/feature_$name.dart';\n\nAppExtensions(\n",
  );
  if (template == 'feature') {
    buffer.writeln('  registerDependencies: register${_pascal(name)}Feature,');
  }
  buffer
    ..writeln('  routes: [...${_camel(name)}Routes],')
    ..write(')');
  return buffer.toString();
}

String _capitalize(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
String _pascal(String name) => name.split('_').map(_capitalize).join();
String _camel(String name) {
  final pascal = _pascal(name);
  return pascal[0].toLowerCase() + pascal.substring(1);
}

Map<String, String> _parse(List<String> args) {
  final options = <String, String>{};
  for (var i = 0; i < args.length; i++) {
    final arg = args[i];
    if (!arg.startsWith('--')) _fail('unexpected argument $arg');
    final key = arg.substring(2);
    if (key == 'no-gen') {
      options[key] = '';
    } else if (i + 1 < args.length) {
      options[key] = args[++i];
    } else {
      _fail('$arg needs a value');
    }
  }
  return options;
}

Future<void> _run(String executable, List<String> args) async {
  print('\$ $executable ${args.join(' ')}');
  final process = await Process.start(
    executable,
    args,
    mode: ProcessStartMode.inheritStdio,
    runInShell: true,
  );
  final code = await process.exitCode;
  if (code != 0) _fail('$executable ${args.first} failed (exit $code)');
}

Never _fail(String message) {
  stderr.writeln('create_feature: $message');
  exit(1);
}
