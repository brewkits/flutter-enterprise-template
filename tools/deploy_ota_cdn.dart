#!/usr/bin/env dart

// ignore_for_file: avoid_print
/// Signs a server-driven UI module for the OTA registry and writes the files
/// to upload. It does not upload anything.
///
///   dart run tools/deploy_ota_cdn.dart <module> <payload.json> \
///       --key ota_private.pem --base-url https://cdn.example.com/ota [--out build/ota]
///
/// Writes `<module>_<version>.json` and `<module>_<version>.manifest.json`, the
/// entry to put in the manifest (`OTA_MANIFEST_URL`). Upload the module first.
/// Serve it as is: the app checks the SHA-256 of the decoded body, so the CDN
/// may compress it in transit (`Content-Encoding`), but the file must not be a
/// `.gz`.
///
/// The key pair is made once, and the private key never enters the repository:
///
///   openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:3072 -out ota_private.pem
///   openssl pkey -in ota_private.pem -pubout | grep -v -- ----- | tr -d '\n'
///
/// The second command prints the value for
/// `--dart-define=OTA_MODULE_PUBLIC_KEY=...`.
library;

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

Future<void> main(List<String> args) async {
  final options = <String, String>{};
  final positional = <String>[];
  for (var i = 0; i < args.length; i++) {
    if (args[i].startsWith('--') && i + 1 < args.length) {
      options[args[i].substring(2)] = args[++i];
    } else {
      positional.add(args[i]);
    }
  }
  final key = options['key'];
  final baseUrl = options['base-url'];
  if (positional.length != 2 || key == null || baseUrl == null) {
    _fail('Usage: dart run tools/deploy_ota_cdn.dart <module> <payload.json> --key <private.pem> --base-url <https url> [--out <dir>]');
  }
  final [module, payloadPath] = positional;
  if (!RegExp(r'^[a-z0-9_]+$').hasMatch(module)) _fail('The module name must be lower_snake_case.');
  if (Uri.tryParse(baseUrl)?.scheme != 'https') _fail('--base-url must be https.');
  if (!File(payloadPath).existsSync()) _fail('Not found: $payloadPath');
  if (!File(key).existsSync()) _fail('Private key not found: $key');

  final body = File(payloadPath).readAsStringSync();
  try {
    if (jsonDecode(body) is! Map) _fail('$payloadPath must hold a JSON object.');
  } on FormatException catch (e) {
    _fail('$payloadPath is not valid JSON: ${e.message}');
  }

  final checksum = sha256.convert(utf8.encode(body)).toString();
  final version = DateTime.now().toUtc().toIso8601String().substring(0, 19).replaceAll(RegExp('[-:]'), '');
  // Must match ModuleMetadata.signedPayload in flutter_base_core.
  final signed = jsonEncode({'checksum': checksum, 'name': module, 'version': version});

  final name = '${module}_$version';
  final entry = {
    'name': module,
    'version': version,
    'sdui_url': '${baseUrl.replaceAll(RegExp(r'/+$'), '')}/$name.json',
    'checksum': checksum,
    'signature': await _sign(signed, key),
  };
  final out = Directory(options['out'] ?? 'build/ota')..createSync(recursive: true);
  File('${out.path}/$name.json').writeAsStringSync(body);
  File('${out.path}/$name.manifest.json').writeAsStringSync(const JsonEncoder.withIndent('  ').convert(entry));
  print('Signed $module v$version. Upload ${out.path}/$name.json, then add ${out.path}/$name.manifest.json to the manifest.');
}

Future<String> _sign(String payload, String keyPath) async {
  final process = await Process.start('openssl', [
    'dgst', '-sha256', '-sigopt', 'rsa_padding_mode:pss', '-sigopt', 'rsa_pss_saltlen:32', '-sign', keyPath, //
  ]);
  process.stdin.write(payload);
  await process.stdin.close();
  final signature = await process.stdout.expand((chunk) => chunk).toList();
  final error = await process.stderr.transform(utf8.decoder).join();
  if (await process.exitCode != 0) _fail('openssl could not sign: $error');
  return base64.encode(signature);
}

Never _fail(String message) {
  stderr.writeln('ERROR: $message');
  exit(1);
}
