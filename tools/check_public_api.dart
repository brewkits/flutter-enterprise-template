// ignore_for_file: avoid_print
/// Keeps a snapshot of each base package's public API and fails when it
/// changes without the snapshot being updated, so a breaking change is seen
/// in review and gets a major version.
///
/// The API of a package is its public libraries (files under `lib/` outside
/// `lib/src/`, generated files excluded) and the public top-level names each
/// declares (classes, enums, mixins, extensions, typedefs, functions,
/// variables). Members are not tracked.
///
///   dart run tools/check_public_api.dart            compare with api/
///   dart run tools/check_public_api.dart --update   rewrite api/
library;

import 'dart:io';

const _generated = [
  '.g.dart',
  '.freezed.dart',
  '.config.dart',
  '.module.dart',
  '.mocks.dart',
];

final _typeDecl = RegExp(
  r'^(?:@\w+(?:\([^)]*\))?\s+)?(?:(?:abstract|sealed|final|base|interface|mixin)\s+)*'
  r'(class|enum|mixin|extension type|extension|typedef)\s+([A-Za-z][A-Za-z0-9_]*)',
);
final _function = RegExp(
  r'^(?!(?:import|export|part|library|return|if|for|while|switch)\b)[A-Za-z][\w<>?, .]*\s+([a-zA-Z][A-Za-z0-9_]*)\s*(?:<[^>]*>)?\(',
);
final _getter = RegExp(
  r'^[A-Za-z][\w<>?, .]*\s+get\s+([a-zA-Z][A-Za-z0-9_]*)\s*(?:=>|\{)',
);
final _variable = RegExp(
  r'^(?:const|final|var|late\s+final|late)\s+(?:[\w<>?, .]+\s+)?([a-zA-Z][A-Za-z0-9_]*)\s*[=;]',
);
final _typedVariable = RegExp(
  r'^[A-Z][\w<>?, .]*\s+([a-zA-Z][A-Za-z0-9_]*)\s*(?:=|;)',
);

void main(List<String> args) {
  final update = args.contains('--update');
  final apiDir = Directory('api')..createSync();
  var failed = false;
  for (final package in _basePackages()) {
    final name = package.uri.pathSegments.where((s) => s.isNotEmpty).last;
    final current = publicApi(package);
    final file = File('${apiDir.path}/$name.txt');
    if (update) {
      file.writeAsStringSync('${current.join('\n')}\n');
      continue;
    }
    final saved = file.existsSync()
        ? file.readAsLinesSync().where((l) => l.isNotEmpty).toSet()
        : <String>{};
    final removed = saved.difference(current.toSet()).toList()..sort();
    final added = current.toSet().difference(saved).toList()..sort();
    if (removed.isEmpty && added.isEmpty) continue;
    failed = true;
    print('── $name: public API changed');
    for (final r in removed) {
      print('  - $r   (removed: breaking, needs a major version)');
    }
    for (final a in added) {
      print('  + $a');
    }
  }
  if (update) {
    print('✅ api/ updated.');
  } else if (failed) {
    print(
      '\nIf the change is intended, run `melos run api:update`, commit api/, '
      'and note it in CHANGELOG.md (removals are breaking).',
    );
    exit(1);
  } else {
    print('✅ Public API matches api/.');
  }
}

/// `library-path: kind Name` lines, sorted.
List<String> publicApi(Directory package) {
  final lib = Directory('${package.path}/lib');
  final entries = <String>[];
  if (!lib.existsSync()) return entries;
  for (final f in lib.listSync(recursive: true).whereType<File>()) {
    final rel = f.path.substring(lib.path.length + 1);
    if (!rel.endsWith('.dart') ||
        rel.startsWith('src/') ||
        _generated.any(rel.endsWith)) {
      continue;
    }
    final text = f.readAsStringSync();
    if (RegExp(r'^part of\b', multiLine: true).hasMatch(text)) continue;
    entries.add('$rel: library');
    // A name re-exported from another library of the base is still this
    // library's API: moving a declaration, also to another package, and
    // leaving an export behind changes nothing for apps, and must not read as
    // a removal.
    for (final (name, kind) in _namesOf(f)) {
      entries.add('$rel: $kind $name');
    }
  }
  entries.sort();
  return entries.toSet().toList();
}

final _export = RegExp(
  r"^export\s+'([^']+)'((?:\s+(?:show|hide)\s+[^;]+?)*)\s*;",
  multiLine: true,
);

/// Package name → its directory, for every package of the base.
final Map<String, Directory> _packages = {
  for (final package in _basePackages()) _packageName(package): package,
};

String _packageName(Directory package) {
  final pubspec = File('${package.path}/pubspec.yaml');
  final match = RegExp(
    r'^name:\s*(\S+)',
    multiLine: true,
  ).firstMatch(pubspec.existsSync() ? pubspec.readAsStringSync() : '');
  return match?.group(1) ?? '';
}

/// Public top-level `(name, kind)` that importing [file] gives: what it
/// declares, and what it exports from the base's packages, through any number
/// of exports. Names from packages outside the base are not followed.
Set<(String, String)> _namesOf(File file, [Set<String> visiting = const {}]) {
  final path = file.absolute.uri.normalizePath().path;
  if (visiting.contains(path) || !file.existsSync()) return {};
  final text = file.readAsStringSync();
  final names = <(String, String)>{};
  for (final export in _export.allMatches(text)) {
    final target = _exported(file, export.group(1)!);
    if (target == null) continue;
    final given = _namesOf(target, {...visiting, path});
    for (final filter
        in RegExp(r'(show|hide)\s+((?:\w+\s*,\s*)*\w+)').allMatches(
          export.group(2)!,
        )) {
      final listed = filter.group(2)!.split(',').map((n) => n.trim()).toSet();
      final show = filter.group(1) == 'show';
      given.removeWhere((n) => listed.contains(n.$1) != show);
    }
    names.addAll(given);
  }
  names.addAll(_declarationsOf(text));
  return names;
}

File? _exported(File from, String uri) {
  if (uri.startsWith('dart:')) return null;
  if (!uri.startsWith('package:')) return File('${from.parent.path}/$uri');
  final slash = uri.indexOf('/');
  final package = _packages[uri.substring('package:'.length, slash)];
  if (package == null) return null;
  return File('${package.path}/lib/${uri.substring(slash + 1)}');
}

/// Public top-level `(name, kind)` declared in [text].
Set<(String, String)> _declarationsOf(String text) {
  final names = <(String, String)>{};
  var depth = 0;
  for (final line in text.split('\n')) {
    if (depth == 0) {
      final name = _declaredName(line);
      if (name != null && !name.$2.startsWith('_')) {
        names.add((name.$2, name.$1));
      }
    }
    depth += _braceDelta(line);
    if (depth < 0) depth = 0;
  }
  return names;
}

(String, String)? _declaredName(String line) {
  if (line.startsWith(' ') || line.startsWith('//') || line.startsWith('}')) {
    return null;
  }
  final type = _typeDecl.firstMatch(line);
  if (type != null) return (type.group(1)!, type.group(2)!);
  final variable = _variable.firstMatch(line);
  if (variable != null) return ('variable', variable.group(1)!);
  final setter = RegExp(
    r'^set\s+([a-zA-Z][A-Za-z0-9_]*)\s*\(',
  ).firstMatch(line);
  if (setter != null) return ('setter', setter.group(1)!);
  final getter = _getter.firstMatch(line);
  if (getter != null) return ('getter', getter.group(1)!);
  final function = _function.firstMatch(line);
  if (function != null && function.group(1) != 'Function') {
    return ('function', function.group(1)!);
  }
  final typed = _typedVariable.firstMatch(line);
  if (typed != null) return ('variable', typed.group(1)!);
  return null;
}

/// Net `{` minus `}` on a line, ignoring those inside string literals and
/// line comments.
int _braceDelta(String line) {
  var delta = 0;
  String? quote;
  for (var i = 0; i < line.length; i++) {
    final c = line[i];
    if (quote != null) {
      if (c == r'\') {
        i++;
      } else if (c == quote) {
        quote = null;
      }
      continue;
    }
    if (c == '/' && i + 1 < line.length && line[i + 1] == '/') break;
    if (c == "'" || c == '"') {
      quote = c;
    } else if (c == '{') {
      delta++;
    } else if (c == '}') {
      delta--;
    }
  }
  return delta;
}

/// The base's own packages from the root pubspec's workspace list: those
/// under `packages/`, not apps or examples.
Iterable<Directory> _basePackages() sync* {
  var inWorkspace = false;
  for (final line in File('pubspec.yaml').readAsLinesSync()) {
    if (line == 'workspace:') {
      inWorkspace = true;
      continue;
    }
    if (line.isNotEmpty && !line.startsWith(' ')) inWorkspace = false;
    final match = RegExp(r'^  - (packages/\S+)').firstMatch(line);
    if (inWorkspace && match != null) yield Directory(match.group(1)!);
  }
}
