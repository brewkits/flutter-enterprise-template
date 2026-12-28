// ignore_for_file: avoid_print

// Manual verification for Rule 4 (no test harness exists for this script —
// it has zero existing test infra, so this documents the check rather than
// adding a framework for a single tool):
//   1. In any feature's lib/ dir (NOT under lib/router/ — see exemption
//      below), add a file containing:
//        export 'package:feature_<name>/presentation/some_file.dart';
//      (or, in that feature's top-level lib/<name>.dart barrel:
//        export 'presentation/some_file.dart';)
//   2. Run `dart run tools/enforce_architecture.dart` — it must fail with a
//      "Rule 4" violation naming that file and line.
//   3. Remove the export and re-run — it must pass again.
//
// lib/router/*.dart is exempt from Rule 4. According to the documented
// package layout, router/ is a feature's *intended* public composition
// surface ("route definitions exported as a list"), and the app layer relies
// on that: packages/flutter_base_runtime/lib/router/app_router.dart imports
// feature_settings/router/settings_routes.dart with `deferred as settings`
// specifically so the whole feature bundle (page + cubit) lazy-loads together
// — which only works if SettingsPage is reachable through that SAME deferred
// library, i.e. re-exported from the router file. (The example features in
// examples/packages follow the same layout.) Initially flagged this
// exact pattern as a violation and "fixed" it by deleting the exports; that
// broke deferred loading (app_router.dart failed to resolve
// settings.SettingsPage). Reverted and added
// this exemption instead — the leak this rule targets is an *arbitrary*
// feature reaching another feature's internals through an unexpected barrel,
// not the app's own documented composition root.

import 'dart:io';

void main() {
  var hasError = false;
  // The base's features, and the example features shown by examples/demo_app,
  // which must follow the same rules.
  final featureDirs = [
    Directory('packages/features'),
    Directory('examples/packages'),
  ].where((d) => d.existsSync()).toList();
  if (featureDirs.isEmpty) {
    print('No features directory found.');
    return;
  }

  final features = [
    for (final dir in featureDirs) ...dir.listSync().whereType<Directory>(),
  ];

  // Build a set of feature names that have a corresponding _api package.
  // e.g. if 'feature_auth_api' exists, then 'feature_auth' has an API package.
  final featureNames = features.map((d) => d.path.split('/').last).toSet();
  final featuresWithApi = <String>{};
  for (final name in featureNames) {
    if (name.endsWith('_api')) {
      final implName = name.substring(0, name.length - 4); // strip '_api'
      if (featureNames.contains(implName)) {
        featuresWithApi.add(implName);
      }
    }
  }

  for (final feature in features) {
    final featureName = feature.path.split('/').last;
    final libDir = Directory('${feature.path}/lib');
    if (!libDir.existsSync()) continue;

    final dartFiles = libDir
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));

    for (final file in dartFiles) {
      final content = file.readAsStringSync();
      final lines = content.split('\n');

      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];

        // ── Rule 4: Forbid re-exporting a feature's own presentation/data
        //    layer through any file in that feature's public surface,
        //    EXCEPT lib/router/*.dart — see the exemption note at the top
        //    of this file for why (deferred-loading route composition). ──
        // Rules 1-3 only catch a violation when the CONSUMER writes a literal
        // `import 'package:feature_X/presentation/...'`. But if feature_X
        // itself re-exports a presentation/data file from some OTHER barrel
        // (not router/), another feature can reach that file via an import
        // path that doesn't start with presentation/ or data/, sliding past
        // every textual check above. Catch the leak at its source instead of
        // trying to trace every transitive import path.
        final isRouterFile = file.path.contains('/router/');
        if (line.startsWith('export ') && !isRouterFile) {
          // Absolute form: export 'package:feature_x/presentation/foo.dart';
          final absoluteExport = RegExp(
            r"export\s+'package:(feature_[^/]+)/(presentation|data)/",
          ).firstMatch(line);
          // Relative form, only meaningful in the package's own top-level
          // barrel file (lib/<feature_name>.dart), where a relative path is
          // resolved against `lib/` itself: export 'presentation/foo.dart';
          final isTopLevelBarrel =
              file.path.endsWith('/lib/$featureName.dart');
          final relativeExport = isTopLevelBarrel
              ? RegExp(r"export\s+'(presentation|data)/").firstMatch(line)
              : null;

          if ((absoluteExport != null &&
                  absoluteExport.group(1) == featureName) ||
              relativeExport != null) {
            final layer = (absoluteExport ?? relativeExport)!.group(
              absoluteExport != null ? 2 : 1,
            );
            print('❌ [Architecture Violation] in ${file.path}:${i + 1}');
            print('   Feature "$featureName" re-exports its own "$layer" '
                'layer from a public-facing file.');
            print('   Line: $line');
            print(
              '   Rule 4: A feature must not re-export presentation/data '
              'files — doing so lets other features reach them through an '
              "import path that Rules 1-3 don't recognize as internal.",
            );
            print(
              '   Fix: Remove this export, or move the re-exported file so '
              "it isn't under presentation/ or data/ if it's meant to be "
              'part of the public API (e.g. expose a route list, not the '
              'widget/cubit itself).',
            );
            hasError = true;
          }
        }

        // Rule 5: inside a feature, domain/ depends on nothing of its own
        // data/ or presentation/ layers (Clean Architecture's dependency
        // rule). The data layer implements domain/'s interfaces, never the
        // other way round.
        if (file.path.contains('/lib/domain/') && line.startsWith('import ')) {
          final own = RegExp(
            "import\\s+'package:$featureName/(data|presentation)/",
          ).firstMatch(line);
          final relative = RegExp(
            r"import\s+'(?:\.\./)+(data|presentation)/",
          ).firstMatch(line);
          final hit = own ?? relative;
          if (hit != null) {
            print('❌ [Architecture Violation] in ${file.path}:${i + 1}');
            print('   Feature "$featureName": domain/ imports its own '
                '"${hit.group(1)}" layer.');
            print('   Line: $line');
            print(
              '   Rule 5: domain/ holds the models, repository interfaces '
              'and use cases; data/ implements them. Move what domain/ needs '
              'into domain/ (see feature_home).',
            );
            hasError = true;
          }
        }

        if (line.startsWith('import ')) {
          // Extract the package name and imported file path.
          final match = RegExp(
            r"import\s+'package:(feature_[^/]+)/([^']+)'",
          ).firstMatch(line);
          if (match != null) {
            final importedFeature = match.group(1)!;
            final importedPath = match.group(2)!;

            // Skip self-imports.
            if (importedFeature == featureName) continue;

            // ── Rule 1: Forbid cross-feature presentation/data imports ──
            if (importedPath.startsWith('presentation/') ||
                importedPath.startsWith('data/')) {
              _reportViolation(
                file: file,
                line: line,
                lineNumber: i + 1,
                featureName: featureName,
                importedFeature: importedFeature,
                rule: 'Rule 1: Features cannot import presentation or data '
                    'layers of other features.',
                fix: 'Expose interfaces via a "_api" package or use '
                    'Domain/DI layer.',
              );
              hasError = true;
              continue;
            }

            // ── Rule 2: Forbid direct domain/ imports from impl packages ──
            // If importing 'feature_X/domain/...' and feature_X has an _api
            // package, the import MUST go through 'feature_X_api' instead.
            if (importedPath.startsWith('domain/') &&
                !importedFeature.endsWith('_api') &&
                featuresWithApi.contains(importedFeature)) {
              _reportViolation(
                file: file,
                line: line,
                lineNumber: i + 1,
                featureName: featureName,
                importedFeature: importedFeature,
                rule: 'Rule 2: "$importedFeature" has an API package '
                    '("${importedFeature}_api"). Import domain contracts '
                    'from the API package, not the impl package.',
                fix: 'Replace "package:$importedFeature/domain/..." with '
                    '"package:${importedFeature}_api/...".',
              );
              hasError = true;
              continue;
            }

            // ── Rule 3: If _api exists, other features must not import
            //    the impl package at all ──
            // Allowed: feature_auth can import feature_auth_api (self-related).
            // Forbidden: feature_splash importing package:feature_auth/...
            //   when feature_auth_api exists.
            if (!importedFeature.endsWith('_api') &&
                featuresWithApi.contains(importedFeature) &&
                featureName != '${importedFeature}_api') {
              _reportViolation(
                file: file,
                line: line,
                lineNumber: i + 1,
                featureName: featureName,
                importedFeature: importedFeature,
                rule: 'Rule 3: "$importedFeature" has an API package. '
                    'Other features must import "${importedFeature}_api" '
                    'instead of the impl package directly.',
                fix: 'Replace "package:$importedFeature/..." with '
                    '"package:${importedFeature}_api/...".',
              );
              hasError = true;
            }
          }
        }
      }
    }
  }

  hasError |= _coreImportsUpwards();
  hasError |= _hasPhysicalDirections();

  if (hasError) {
    print('\n❌ Architecture check failed! Please fix the violations above.');
    exit(1);
  } else {
    print(
      '✅ Architecture check passed. No cross-feature dependency violations '
      'found.',
    );
  }
}

/// Rule 7: the base's widgets are laid out in reading direction, so that they
/// turn round in Arabic or Hebrew. Refuses a left or right that has a start or
/// end form. End the line with `// physical` where left really means left.
bool _hasPhysicalDirections() {
  final physical = RegExp(
    r'\bAlignment\.(?:center|top|bottom)(?:Left|Right)\b|\bTextAlign\.(?:left|right)\b',
  );
  final sides = RegExp(r'\bEdgeInsets\.only\(((?:[^()]|\([^()]*\))*)\)|\bPositioned\(([\s\S]*?)child:');
  final fromLTRB = RegExp(r'\bEdgeInsets\.fromLTRB\(([^(),]+),[^(),]+,([^(),]+),[^(),]+\)');
  String? side(String arguments, String name) => RegExp('\\b$name:\\s*([^,]+)').firstMatch(arguments)?.group(1)?.trim();
  var found = false;
  for (final root in ['packages/features', 'packages/flutter_base_ui', 'packages/flutter_base_core', 'packages/flutter_base_runtime']) {
    for (final file in Directory(root).listSync(recursive: true).whereType<File>()) {
      // Server-driven UI: the server names the side it means.
      if (!file.path.endsWith('.dart') || !file.path.contains('/lib/') || file.path.contains('/sdui/')) continue;
      final source = file.readAsStringSync();
      final hits = [
        ...physical.allMatches(source),
        for (final m in sides.allMatches(source))
          if (side(m[1] ?? m[2]!, 'left') != side(m[1] ?? m[2]!, 'right')) m,
        for (final m in fromLTRB.allMatches(source))
          if (m[1]!.trim() != m[2]!.trim()) m,
      ];
      for (final hit in hits) {
        final line = '\n'.allMatches(source.substring(0, hit.start)).length;
        final text = source.split('\n')[line];
        if (text.trimRight().endsWith('// physical')) continue;
        print('❌ [Architecture Violation] in ${file.path}:${line + 1}');
        print('   Line: ${text.trim()}');
        print('   Rule 7: use the Directional form (start, end), or end the line with "// physical".');
        found = true;
      }
    }
  }
  return found;
}

/// Rule 6: the packages under packages/core/ are the bottom of the base.
/// They import neither `flutter_base_core`, which exports them, nor anything
/// above it, and the three split from it only import downwards: network,
/// then storage, then utils. pub accepts a cycle between path packages, so
/// nothing else would notice.
bool _coreImportsUpwards() {
  const order = ['core_utils', 'core_storage', 'core_network'];
  final internal = RegExp(
    r"^(?:import|export)\s+'package:(flutter_base_\w+|feature_\w+|core_\w+)/",
  );
  var found = false;
  for (final package in Directory('packages/core').listSync().whereType<Directory>()) {
    final name = package.path.split('/').last;
    final lib = Directory('${package.path}/lib');
    if (!lib.existsSync()) continue;
    for (final file in lib.listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final target = internal.firstMatch(lines[i])?.group(1);
        if (target == null) continue;
        final rank = order.indexOf(target);
        // The other core packages hold interfaces and state; the split ones
        // implement them, so an interface package importing one is upwards.
        final upwards =
            !target.startsWith('core_') || (rank >= 0 && rank > order.indexOf(name) && target != name);
        if (!upwards) continue;
        print('❌ [Architecture Violation] in ${file.path}:${i + 1}');
        print('   Line: ${lines[i]}');
        print('   Rule 6: "$name" must not import "$target", which is above it.');
        found = true;
      }
    }
  }
  return found;
}

void _reportViolation({
  required File file,
  required String line,
  required int lineNumber,
  required String featureName,
  required String importedFeature,
  required String rule,
  required String fix,
}) {
  print('❌ [Architecture Violation] in ${file.path}:$lineNumber');
  print(
    '   Feature "$featureName" has a forbidden import from '
    '"$importedFeature"',
  );
  print('   Line: $line');
  print('   $rule');
  print('   Fix: $fix');
}
