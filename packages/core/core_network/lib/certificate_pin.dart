import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Certificate pins, as checked by `PinnedHttpClientAdapter`.
///
/// Two formats are accepted:
///
/// - **Public-key pin (recommended):** `sha256/<base64>`, the SHA-256 of the
///   certificate's DER-encoded SubjectPublicKeyInfo, the same format as
///   OkHttp, Android's network security config and `NSPinnedDomains`. It
///   survives a certificate renewal that keeps the key, so pin the current
///   key and a backup key kept offline.
/// - **Certificate pin (older):** 64 hex characters, the SHA-256 of the
///   whole certificate. It changes with every renewal; kept so pins already
///   shipped keep working.
///
/// Get a public-key pin with `tools/get_ssl_fingerprints.sh` or:
///
/// ```bash
/// openssl s_client -connect api.example.com:443 -servername api.example.com </dev/null 2>/dev/null \
///   | openssl x509 -pubkey -noout | openssl pkey -pubin -outform der \
///   | openssl dgst -sha256 -binary | base64
/// ```
abstract final class CertificatePin {
  static const String _prefix = 'sha256/';

  /// The public-key pin (`sha256/<base64>`) of a DER-encoded certificate.
  static String publicKeyPinOf(Uint8List der) =>
      '$_prefix${base64.encode(sha256.convert(subjectPublicKeyInfoOf(der)).bytes)}';

  /// The certificate pin (uppercase hex SHA-256 of the whole DER).
  static String certificatePinOf(Uint8List der) => sha256.convert(der).toString().toUpperCase();

  /// True when [pin] is in one of the two accepted formats.
  static bool isValid(String pin) => _isPublicKeyPin(pin) || _isCertificatePin(pin);

  /// True when [der] matches one of [pins]. Pins in neither format are
  /// ignored.
  static bool matches(Uint8List der, Iterable<String> pins) {
    String? keyPin;
    String? certPin;
    for (final raw in pins) {
      final pin = raw.trim();
      if (_isPublicKeyPin(pin)) {
        keyPin ??= publicKeyPinOf(der);
        if (pin == keyPin) return true;
      } else if (_isCertificatePin(pin)) {
        certPin ??= certificatePinOf(der);
        if (pin.toUpperCase() == certPin) return true;
      }
    }
    return false;
  }

  static bool _isPublicKeyPin(String pin) {
    if (!pin.startsWith(_prefix)) return false;
    try {
      return base64.decode(pin.substring(_prefix.length)).length == 32;
    } on FormatException {
      return false;
    }
  }

  static final RegExp _hex64 = RegExp(r'^[0-9A-Fa-f]{64}$');
  static bool _isCertificatePin(String pin) => _hex64.hasMatch(pin);

  /// The DER bytes (tag, length and content) of the certificate's
  /// SubjectPublicKeyInfo. Throws [FormatException] for anything that is not
  /// an X.509 certificate.
  ///
  /// ```text
  /// Certificate  ::= SEQUENCE { tbsCertificate, signatureAlgorithm, signature }
  /// TBSCertificate ::= SEQUENCE {
  ///   [0] version OPTIONAL, serialNumber, signature, issuer, validity,
  ///   subject, subjectPublicKeyInfo, ... }
  /// ```
  static Uint8List subjectPublicKeyInfoOf(Uint8List der) {
    final certificate = _Tlv.read(der, 0);
    _expect(certificate.tag == 0x30, 'certificate is not a SEQUENCE');
    final tbs = _Tlv.read(der, certificate.contentStart);
    _expect(tbs.tag == 0x30, 'tbsCertificate is not a SEQUENCE');
    var offset = tbs.contentStart;
    var element = _Tlv.read(der, offset);
    if (element.tag == 0xA0) {
      // Explicit version tag.
      offset = element.end;
      element = _Tlv.read(der, offset);
    }
    // serialNumber, signature, issuer, validity, subject.
    for (var i = 0; i < 5; i++) {
      offset = element.end;
      _expect(offset < tbs.end, 'tbsCertificate ended early');
      element = _Tlv.read(der, offset);
    }
    _expect(element.tag == 0x30 && element.end <= tbs.end, 'no SubjectPublicKeyInfo');
    return Uint8List.sublistView(der, element.start, element.end);
  }

  static void _expect(bool ok, String message) {
    if (!ok) throw FormatException('Not an X.509 certificate: $message');
  }
}

/// One DER tag-length-value element.
final class _Tlv {
  _Tlv(this.tag, this.start, this.contentStart, this.end);

  factory _Tlv.read(Uint8List der, int start) {
    if (start + 2 > der.length) throw const FormatException('DER element past the end');
    final tag = der[start];
    var length = der[start + 1];
    var offset = start + 2;
    if (length & 0x80 != 0) {
      final count = length & 0x7F;
      if (count == 0 || count > 4 || offset + count > der.length) {
        throw const FormatException('Unsupported DER length');
      }
      length = 0;
      for (var i = 0; i < count; i++) {
        length = (length << 8) | der[offset + i];
      }
      offset += count;
    }
    final end = offset + length;
    if (end > der.length) throw const FormatException('DER element past the end');
    return _Tlv(tag, start, offset, end);
  }

  final int tag;
  final int start;
  final int contentStart;
  final int end;
}
