import 'dart:convert';
import 'dart:io';

import 'package:core_network/ota/module_registry_service.dart';
import 'package:core_utils/asymmetric_verifier.dart';
import 'package:flutter_test/flutter_test.dart';

/// Real keys and signatures from OpenSSL. With a fake verifier in every other
/// test, nobody noticed that the real one refused all signatures.
void main() {
  final hasOpenssl = Process.runSync('which', ['openssl']).exitCode == 0;

  group('AsymmetricSignatureVerifier', skip: hasOpenssl ? null : 'needs openssl', () {
    late Directory dir;
    late String publicKey;
    late String signature;

    List<int> openssl(List<String> args) {
      final result = Process.runSync('openssl', args, stdoutEncoding: null);
      if (result.exitCode != 0) throw StateError('openssl failed: ${result.stderr}');
      return result.stdout as List<int>;
    }

    setUpAll(() {
      dir = Directory.systemTemp.createTempSync('verifier');
      final key = '${dir.path}/key.pem';
      openssl(['genpkey', '-algorithm', 'RSA', '-pkeyopt', 'rsa_keygen_bits:2048', '-out', key]);
      publicKey = utf8.decode(openssl(['pkey', '-in', key, '-pubout']));
      File('${dir.path}/payload').writeAsStringSync('payload');
      signature = base64.encode(
        openssl([
          'dgst', '-sha256', '-sigopt', 'rsa_padding_mode:pss', '-sigopt', 'rsa_pss_saltlen:32', //
          '-sign', key, '${dir.path}/payload',
        ]),
      );
    });
    tearDownAll(() => dir.deleteSync(recursive: true));

    test('accepts a valid signature', () {
      expect(AsymmetricSignatureVerifier(publicKey).verify('payload', signature), isTrue);
    });

    test('accepts the key as one line of base64, as in a dart-define', () {
      final oneLine = publicKey.split('\n').where((l) => !l.startsWith('-----')).join();
      expect(AsymmetricSignatureVerifier(oneLine).verify('payload', signature), isTrue);
    });

    test('refuses changed content, and garbage without throwing', () {
      final verifier = AsymmetricSignatureVerifier(publicKey);
      expect(verifier.verify('payloaD', signature), isFalse);
      expect(verifier.verify('payload', ''), isFalse);
      expect(verifier.verify('payload', 'not base64!'), isFalse);
      expect(AsymmetricSignatureVerifier('nonsense').verify('payload', signature), isFalse);
    });

    test('a module signed by tools/deploy_ota_cdn.dart verifies', () {
      final out = '${dir.path}/out';
      File('${dir.path}/promo.json').writeAsStringSync('{"type":"banner"}');
      final result = Process.runSync('dart', [
        'run', 'tools/deploy_ota_cdn.dart', 'promo', '${dir.path}/promo.json', //
        '--key', '${dir.path}/key.pem', '--base-url', 'https://cdn.example.com/ota/', '--out', out,
      ], workingDirectory: '../../..');
      expect(result.exitCode, 0, reason: '${result.stderr}');
      final entry = Directory(out).listSync().whereType<File>().firstWhere((f) => f.path.endsWith('.manifest.json'));
      final metadata = ModuleMetadata.fromJson(jsonDecode(entry.readAsStringSync()) as Map<String, dynamic>);

      expect(ModuleRegistryServiceImpl.checksumMatches('{"type":"banner"}', metadata.checksum), isTrue);
      final verifier = AsymmetricSignatureVerifier(publicKey);
      expect(verifier.verify(metadata.signedPayload, metadata.signature), isTrue);
      expect(verifier.verify(metadata.signedPayload.replaceFirst('promo', 'other'), metadata.signature), isFalse);
    });
  });
}
