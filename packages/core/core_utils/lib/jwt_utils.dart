import 'dart:convert';

class JwtUtils {
  /// Checks if the provided JWT token is expiring within the given [buffer].
  /// [now] is the device's time unless the caller knows the server's.
  static bool isTokenExpiring(
    String token, {
    Duration buffer = const Duration(seconds: 30),
    DateTime? now,
  }) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return false;

      final payload = _decodeBase64(parts[1]);
      final payloadMap = json.decode(payload) as Map<String, dynamic>;

      if (payloadMap.containsKey('exp')) {
        final exp = payloadMap['exp'] as int;
        // JWT exp is in seconds
        final expiry = DateTime.fromMillisecondsSinceEpoch(exp * 1000);
        return expiry.difference(now ?? DateTime.now()) <= buffer;
      }
      return false;
    } on Exception catch (_) {
      return false;
    }
  }

  static String _decodeBase64(String str) {
    var output = str.replaceAll('-', '+').replaceAll('_', '/');
    final remainder = output.length % 4;
    if (remainder == 2) {
      output += '==';
    } else if (remainder == 3) {
      output += '=';
    } else if (remainder != 0) {
      throw Exception('Illegal base64url string!');
    }
    return utf8.decode(base64Url.decode(output));
  }
}
