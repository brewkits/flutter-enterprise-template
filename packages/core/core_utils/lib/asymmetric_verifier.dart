import 'dart:convert';

import 'package:core_utils/log_util.dart';
import 'package:pointycastle/asn1.dart';
import 'package:pointycastle/export.dart';

/// Verifies RSA-PSS signatures for OTA payloads.
///
/// The format is what OpenSSL writes with a 32-byte salt:
/// ```sh
/// openssl dgst -sha256 -sigopt rsa_padding_mode:pss -sigopt rsa_pss_saltlen:32 \
///   -sign private.pem payload | base64
/// ```
///
/// Uses a hardcoded public key to ensure that remote configuration (like
/// SSL fingerprints) has not been tampered with by a MITM or a compromised CDN.
class AsymmetricSignatureVerifier {
  AsymmetricSignatureVerifier(this.publicKeyPem);

  final String publicKeyPem;

  static const int _saltLength = 32;

  /// Verifies that [signatureBase64] is a valid RSA-PSS signature of [dataString].
  bool verify(String dataString, String signatureBase64) {
    try {
      final publicKey = _parsePublicKey(publicKeyPem);
      // Built directly: the registry has no 'SHA-256/RSA/PSS', the name used
      // before, and PSS also needs the salt length. Either mistake threw, and
      // the catch below refused every signature, valid ones included.
      final signer = PSSSigner(RSAEngine(), SHA256Digest(), SHA256Digest())
        ..init(
          false,
          ParametersWithSaltConfiguration(
            PublicKeyParameter<RSAPublicKey>(publicKey),
            FortunaRandom(), // only used for signing
            _saltLength,
          ),
        );

      final dataBytes = utf8.encode(dataString);
      final signatureBytes = base64.decode(signatureBase64);

      final signature = PSSSignature(signatureBytes);
      return signer.verifySignature(dataBytes, signature);
    } on Object catch (e) {
      // Errors too: a malformed key or signature is a refusal, not a crash.
      Log.e('SignatureVerifier: verification failed', error: e);
      return false;
    }
  }

  RSAPublicKey _parsePublicKey(String pem) {
    final lines = pem.split('\n');
    final base64Key = lines
        .where((line) => !line.startsWith('-----'))
        .join()
        .replaceAll('\r', '')
        .replaceAll(' ', '');

    final keyBytes = base64.decode(base64Key);
    final asn1Parser = ASN1Parser(keyBytes);
    final topLevelSeq = asn1Parser.nextObject() as ASN1Sequence;

    final elements = topLevelSeq.elements;
    if (elements == null || elements.isEmpty) {
      throw const FormatException('Invalid Public Key structure: empty sequence');
    }

    ASN1Sequence rsaSequence;
    if (elements.length == 2 &&
        elements[0] is ASN1Sequence &&
        elements[1] is ASN1BitString) {
      // This is X.509 / SubjectPublicKeyInfo format (standard PEM public key)
      final bitString = elements[1] as ASN1BitString;
      final valueBytes = bitString.valueBytes;
      if (valueBytes == null || valueBytes.isEmpty) {
        throw const FormatException('Invalid Public Key: empty bit string');
      }
      // Skip the first byte which is the unused bits padding indicator (usually 0x00)
      final pkcs1Bytes = valueBytes.sublist(1);
      final pkcs1Parser = ASN1Parser(pkcs1Bytes);
      rsaSequence = pkcs1Parser.nextObject() as ASN1Sequence;
    } else {
      // Assume PKCS#1 format directly
      rsaSequence = topLevelSeq;
    }

    final rsaElements = rsaSequence.elements;
    if (rsaElements == null || rsaElements.length < 2) {
      throw const FormatException('Invalid RSA Public Key: too few elements');
    }

    final modulus = rsaElements[0] as ASN1Integer;
    final exponent = rsaElements[1] as ASN1Integer;

    return RSAPublicKey(modulus.integer!, exponent.integer!);
  }
}
