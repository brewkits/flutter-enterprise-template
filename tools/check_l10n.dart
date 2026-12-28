#!/usr/bin/env dart

// ignore_for_file: avoid_print
/// CI guard: verifies that every locale's .arb file has the same set of
/// message keys as the base (en) locale, for every l10n directory in the
/// workspace.
///
/// A missing key doesn't fail codegen (flutter_localizations falls back to
/// the base locale silently), so without this check, missing translations
/// only surface when a real user hits that string in production.
///
/// Run via: `melos run check:l10n`. This is a standalone report/check —
/// it is intentionally NOT part of `ci:build:prod` yet, since (as of this
/// writing) `ja` has 108 and `vi` has 16 untranslated messages already.
/// Wire it into the build gate once those are filled in.
library;

import 'dart:convert';
import 'dart:io';

/// Each entry is a directory containing `app_<locale>.arb` files, with `en`
/// treated as the base locale every other locale is compared against.
const _l10nDirs = [
  'packages/flutter_base_runtime/lib/l10n',
  'packages/flutter_base_core/lib/l10n',
];

void main() {
  var allPassed = true;

  for (final dirPath in _l10nDirs) {
    final dir = Directory(dirPath);
    if (!dir.existsSync()) {
      print('⚠️   check:l10n — directory not found: $dirPath');
      continue;
    }

    final arbFiles = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.arb'))
        .toList();

    final enFiles = arbFiles.where((f) => f.path.endsWith('app_en.arb'));
    final baseFile = enFiles.isEmpty ? null : enFiles.first;
    if (baseFile == null) {
      print('⚠️   check:l10n — no app_en.arb (base locale) found in $dirPath');
      continue;
    }

    final baseKeys = _messageKeys(baseFile);

    for (final file in arbFiles) {
      if (file.path == baseFile.path) continue;

      final locale = _localeOf(file.path);
      final keys = _messageKeys(file);
      final missing = baseKeys.difference(keys);
      final extra = keys.difference(baseKeys);

      if (missing.isNotEmpty) {
        allPassed = false;
        print(
          '❌  check:l10n — $dirPath [$locale]: '
          '${missing.length} untranslated message(s): '
          '${(missing.toList()..sort()).join(', ')}',
        );
      }
      if (extra.isNotEmpty) {
        // Not a failure — an extra key just means en.arb hasn't caught up —
        // but worth surfacing since it usually means a typo'd key.
        print(
          '⚠️   check:l10n — $dirPath [$locale]: '
          '${extra.length} key(s) not present in the base locale: '
          '${(extra.toList()..sort()).join(', ')}',
        );
      }
    }
  }

  if (!allPassed) {
    exitCode = 1;
  } else {
    print('✅  check:l10n — all locales have full key parity.');
  }
}

String _localeOf(String path) {
  final name = path.split(Platform.pathSeparator).last;
  final match = RegExp(r'app_([a-zA-Z_]+)\.arb$').firstMatch(name);
  return match?.group(1) ?? name;
}

/// Message keys only — excludes ARB metadata keys (`@@locale`, `@key`
/// descriptions) which are not translatable strings.
Set<String> _messageKeys(File file) {
  final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  return json.keys.where((k) => !k.startsWith('@')).toSet();
}
