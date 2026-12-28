import 'dart:convert';

import 'package:meta/meta.dart';

/// A request-signing key the backend issues for one session.
///
/// The backend returns it with the tokens on login and on every refresh
/// (see doc/architecture/hmac_session_keys.md). The client signs API
/// requests with [secret] and names the key with [id]; the secret itself is
/// never sent back. Unlike the app-wide key, it is not in the app binary and
/// it dies with the session.
@immutable
class SessionSigningKey {
  const SessionSigningKey({
    required this.id,
    required this.secret,
    this.expiresAt,
  });

  /// Reads `signing_key_id`, `signing_key` (base64 or base64url, at least 16
  /// bytes) and the optional `signing_key_expires_at` (epoch seconds or an
  /// ISO 8601 string) from a login or refresh payload. Returns null when the
  /// backend sent no usable key, which keeps the app-key signature (v1).
  static SessionSigningKey? fromTokenPayload(Map<dynamic, dynamic>? payload) {
    if (payload == null) return null;
    final id = payload['signing_key_id'];
    final encoded = payload['signing_key'];
    if (id is! String || id.isEmpty || encoded is! String) return null;
    final secret = _decodeBase64(encoded);
    if (secret == null || secret.length < minSecretBytes) return null;
    return SessionSigningKey(
      id: id,
      secret: List<int>.unmodifiable(secret),
      expiresAt: _parseExpiry(payload['signing_key_expires_at']),
    );
  }

  /// Reads the form [encode] writes. Returns null for anything else.
  static SessionSigningKey? decode(String? stored) {
    if (stored == null || stored.isEmpty) return null;
    try {
      final map = jsonDecode(stored);
      if (map is! Map) return null;
      final id = map['id'];
      final secret = map['secret'];
      final exp = map['exp'];
      if (id is! String || secret is! String) return null;
      final bytes = _decodeBase64(secret);
      if (bytes == null || bytes.length < minSecretBytes) return null;
      return SessionSigningKey(
        id: id,
        secret: List<int>.unmodifiable(bytes),
        expiresAt: exp is int
            ? DateTime.fromMillisecondsSinceEpoch(exp, isUtc: true)
            : null,
      );
    } on FormatException {
      return null;
    }
  }

  /// Shortest secret accepted (128 bits). The backend should send 32 bytes.
  static const int minSecretBytes = 16;

  /// Opaque key id, sent as `X-Key-Id`.
  final String id;

  /// Raw key bytes. Never log or send these.
  final List<int> secret;

  /// When the backend stops accepting this key, if it said.
  final DateTime? expiresAt;

  /// Whether the key is past [expiresAt] at [now]. [leeway] treats a key as
  /// expired a little early, so a request is not sent with a key that runs
  /// out on the way.
  bool isExpiredAt(
    DateTime now, {
    Duration leeway = const Duration(seconds: 30),
  }) {
    final exp = expiresAt;
    return exp != null && !now.isBefore(exp.subtract(leeway));
  }

  /// Storage form (JSON). Store it only in secure storage.
  String encode() => jsonEncode(<String, Object?>{
        'id': id,
        'secret': base64UrlEncode(secret),
        if (expiresAt != null) 'exp': expiresAt!.millisecondsSinceEpoch,
      });

  @override
  String toString() => 'SessionSigningKey(id: $id, expiresAt: $expiresAt)';

  static List<int>? _decodeBase64(String value) {
    final trimmed = value.trim();
    try {
      return base64Url.decode(base64Url.normalize(trimmed));
    } on FormatException {
      try {
        return base64.decode(base64.normalize(trimmed));
      } on FormatException {
        return null;
      }
    }
  }

  static DateTime? _parseExpiry(Object? value) {
    if (value is int) {
      return DateTime.fromMillisecondsSinceEpoch(value * 1000, isUtc: true);
    }
    if (value is String) return DateTime.tryParse(value)?.toUtc();
    return null;
  }
}
