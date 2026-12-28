#!/usr/bin/env dart

// ignore_for_file: avoid_print
/// CI guard for the pinned certificates: SslConfig.allowedFingerprints and the
/// app's own `AppExtensions(pinnedCertificates: ...)`.
///
/// Run via: `melos run check:ssl`
/// Another app than the reference app: `--app apps/my_app`.
///
/// An empty list is a WARNING, not a failure. This repository is a template:
/// it has no domain of its own, so it can never carry real fingerprints, and
/// failing on empty made the check red on every push to main forever — which
/// trains people to ignore the whole CI stage. Runtime safety does not depend
/// on this check either: `RestClient` refuses every connection while
/// `SslConfig.isConfigured` is false, so an unconfigured build cannot silently
/// talk to a server unpinned.
///
/// With `--release` (used by the production release workflow) an empty list
/// FAILS: RestClient refuses every connection while the list is empty, so a
/// release built that way cannot reach the API at all.
///
/// What this still FAILS on:
///   - ssl_config.dart or the list is missing (the guard itself is broken)
///   - an entry that is neither a public-key pin (`sha256/<base64 of 32
///     bytes>`) nor a 64-character hex certificate SHA-256 — a typo'd or
///     colon-separated pin pins nothing and is far more dangerous than an
///     obviously empty list, because it looks configured.
library;

import 'dart:convert';
import 'dart:io';

/// Same rule as `CertificatePin.isValid` in flutter_base_core.
bool _validPin(String pin) {
  if (RegExp(r'^[0-9A-Fa-f]{64}$').hasMatch(pin)) return true;
  if (!pin.startsWith('sha256/')) return false;
  try {
    return base64.decode(pin.substring(7)).length == 32;
  } on FormatException {
    return false;
  }
}

String _withoutComments(String source) => source
    .replaceAll(RegExp(r'/\*.*?\*/', dotAll: true), '')
    // Not the `//` inside a base64 pin or a URL.
    .replaceAll(RegExp(r'^\s*//[^\n]*', multiLine: true), '')
    .replaceAll(RegExp(r'\s//[^\n]*'), '');

Iterable<String> _strings(String source) => RegExp("'([^']*)'|\"([^\"]*)\"")
    .allMatches(source)
    .map((m) => m.group(1) ?? m.group(2) ?? '');

/// The pins the app passes as `pinnedCertificates: [...]`, written in place
/// or as the name of a list declared in the app.
List<String> _appPins(Directory lib) {
  final source = lib
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .map((f) => _withoutComments(f.readAsStringSync()))
      .join('\n');
  final pins = <String>[];
  for (final use in RegExp(r'pinnedCertificates:\s*(?:const\s*)?(?:<String>\s*)?(\[[^\]]*\]|[\w.]+)').allMatches(source)) {
    final value = use.group(1)!;
    if (value.startsWith('[')) {
      pins.addAll(_strings(value));
      continue;
    }
    final name = RegExp.escape(value.split('.').last);
    final list = RegExp('\\b$name\\s*=\\s*(?:const\\s*)?(?:<String>\\s*)?\\[([^\\]]*)\\]').firstMatch(source);
    if (list == null) {
      print('⚠️   check:ssl — cannot read the pins in "$value"; write them as a list literal.');
      continue;
    }
    pins.addAll(_strings(list.group(1)!));
  }
  return pins;
}

void main(List<String> args) {
  final release = args.contains('--release');
  final sslConfigFile = File(
    'packages/core/core_network/lib/ssl_config.dart',
  );

  if (!sslConfigFile.existsSync()) {
    print('❌  check:ssl — ssl_config.dart not found at expected path.');
    exitCode = 1;
    return;
  }

  final content = sslConfigFile.readAsStringSync();

  final listMatch = RegExp(
    r'allowedFingerprints\s*=\s*\[(.*?)\]',
    dotAll: true,
  ).firstMatch(content);

  if (listMatch == null) {
    print(
      '❌  check:ssl — Could not locate allowedFingerprints in ssl_config.dart.',
    );
    exitCode = 1;
    return;
  }

  final listBody = _withoutComments(listMatch.group(1) ?? '');

  final appIndex = args.indexOf('--app');
  final app = appIndex >= 0 && appIndex + 1 < args.length
      ? args[appIndex + 1]
      : 'apps/flutter_base_app';
  final appLib = Directory('$app/lib');
  if (!appLib.existsSync()) {
    print('❌  check:ssl — $app/lib not found.');
    exitCode = 1;
    return;
  }

  final fingerprints = [..._strings(listBody), ..._appPins(appLib)];

  if (fingerprints.isEmpty && release) {
    print('''
❌  check:ssl --release FAILED — no certificate is pinned.

RestClient refuses every connection while the list is empty, so this release
could not reach the API. In AppExtensions(pinnedCertificates: ...) or
SslConfig.allowedFingerprints, add the current and next certificate fingerprints
(see doc/processes/ssl_rotation_runbook.md) before tagging a release.
''');
    exitCode = 1;
    return;
  }

  if (fingerprints.isEmpty) {
    print('''
⚠️   check:ssl — SslConfig.allowedFingerprints is empty.

That is expected for this template, and RestClient blocks all traffic while it
stays empty, so nothing ships unpinned by accident.

An app built from this template MUST add real pins before release. Prefer
public-key pins, which survive a renewal that keeps the key:
  tools/get_ssl_fingerprints.sh api.yourapp.com

Pin two keys (the current one and a backup kept offline) so certificates can
rotate without locking users out. See doc/processes/ssl_rotation_runbook.md.
''');
    return;
  }

  final malformed = fingerprints.where((f) => !_validPin(f)).toList();

  if (malformed.isNotEmpty) {
    print('''
❌  check:ssl FAILED — ${malformed.length} fingerprint(s) are not a valid
SHA-256 hex digest. A fingerprint that does not parse pins nothing, while
making the build look configured:

${malformed.map((f) => '  - "$f"').join('\n')}

Expected a public-key pin, e.g.
  sha256/AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8=
or a certificate SHA-256: 64 hex characters, no colons.
''');
    exitCode = 1;
    return;
  }

  print(
    '✅  check:ssl — ${fingerprints.length} valid fingerprint(s) configured.',
  );
  if (fingerprints.length == 1) {
    print(
      '⚠️   Only one is pinned. Keep the next certificate pinned too, or a '
      'rotation will lock every user out until a new build ships.',
    );
  }
}
