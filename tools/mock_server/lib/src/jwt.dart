import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Minimal HS256 JWT (header.payload.signature, base64url without padding).
/// The client only reads `exp`, but a real signature lets the server reject
/// forged or expired tokens.
class Jwt {
  Jwt(this.secret);

  final String secret;

  String sign(Map<String, dynamic> payload) {
    final header = _b64(jsonEncode(<String, dynamic>{'alg': 'HS256', 'typ': 'JWT'}));
    final body = _b64(jsonEncode(payload));
    final sig = _sig('$header.$body');
    return '$header.$body.$sig';
  }

  /// Returns the payload when the signature is valid, otherwise null.
  /// Expiry / epoch checks are done by the caller.
  Map<String, dynamic>? verify(String token) {
    final parts = token.split('.');
    if (parts.length != 3) return null;
    final expected = _sig('${parts[0]}.${parts[1]}');
    if (!_constantTimeEquals(expected, parts[2])) return null;
    try {
      final decoded = jsonDecode(_unb64(parts[1]));
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  String _sig(String data) {
    final mac = Hmac(sha256, utf8.encode(secret)).convert(utf8.encode(data));
    return base64Url.encode(mac.bytes).replaceAll('=', '');
  }

  static String _b64(String s) =>
      base64Url.encode(utf8.encode(s)).replaceAll('=', '');

  static String _unb64(String s) {
    var out = s;
    while (out.length % 4 != 0) {
      out += '=';
    }
    return utf8.decode(base64Url.decode(out));
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}
