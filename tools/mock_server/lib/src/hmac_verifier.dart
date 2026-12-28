import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'envelope.dart';

/// Server-side verification of the client's `HmacInterceptor` signature.
///
/// Client algorithm (packages/flutter_base_core/.../hmac_interceptor.dart):
///   secret    = xApiKey + deviceId            (deviceId = X-Device-ID header)
///   message   = path + timestamp + query + body
///   signature = hex(HMAC-SHA256(secret, message))
/// where `query` / `body` are canonical JSON (sorted keys, whole doubles as
/// ints) and `timestamp` is epoch milliseconds (server-time corrected).
///
/// Both the key material (xApiKey, device id) live on the client, so this is
/// integrity + replay protection only — see doc/audits/security_and_privacy.md.
class HmacVerifier {
  HmacVerifier({required this.apiKey, required this.tolerance});

  final String apiKey;
  final Duration tolerance;

  static const int _maxDepth = 20;

  /// Throws [ApiFailure] on any mismatch.
  void verify({
    required String rawPath,
    required String path,
    required Map<String, List<String>> query,
    required String rawBody,
    required Map<String, String> headers,
    required DateTime serverNow,
  }) {
    final timestamp = headers['x-timestamp'];
    final signature = headers['x-signature'];
    final deviceId = headers['x-device-id'];
    if (timestamp == null || signature == null || deviceId == null) {
      throw ApiFailure(401, Codes.badSignature, 'Missing signature headers');
    }

    final ts = int.tryParse(timestamp);
    if (ts == null) {
      throw ApiFailure(401, Codes.badTimestamp, 'Malformed timestamp');
    }
    final skew = (serverNow.millisecondsSinceEpoch - ts).abs();
    if (skew > tolerance.inMilliseconds) {
      throw ApiFailure(401, Codes.badTimestamp, 'Timestamp outside tolerance');
    }

    final secret = utf8.encode('$apiKey$deviceId');
    final body = canonicalBody(rawBody);

    // The client signs `options.path` verbatim, which may or may not carry a
    // leading slash or an inline query string, so accept those spellings.
    final pathCandidates = <String>{
      path,
      path.startsWith('/') ? path.substring(1) : '/$path',
      rawPath,
      rawPath.startsWith('/') ? rawPath.substring(1) : '/$rawPath',
    };
    final queryCandidates = _queryCandidates(query);

    for (final p in pathCandidates) {
      for (final q in queryCandidates) {
        final expected = Hmac(sha256, secret)
            .convert(utf8.encode('$p$timestamp$q$body'))
            .toString();
        if (_constantTimeEquals(expected, signature)) return;
      }
    }
    throw ApiFailure(401, Codes.badSignature, 'Signature mismatch');
  }

  /// Nonces seen inside the timestamp window, with their timestamps.
  final Map<String, int> _nonces = <String, int>{};

  /// Verifies a session-key (v2) signature with [secret], the key named by
  /// `X-Key-Id`. String-to-sign (doc/architecture/hmac_session_keys.md):
  ///
  ///   FB-HMAC-SHA256-V2 \n METHOD \n path \n timestamp \n nonce \n
  ///   canonicalQuery \n canonicalBody
  ///
  /// [path] is the URI path as sent, [query] the URL's own parameters (all
  /// strings). A nonce is accepted once per timestamp window.
  void verifyV2({
    required String method,
    required String path,
    required Map<String, List<String>> query,
    required String rawBody,
    required Map<String, String> headers,
    required DateTime serverNow,
    required List<int> secret,
  }) {
    final timestamp = headers['x-timestamp'];
    final signature = headers['x-signature'];
    final nonce = headers['x-nonce'];
    if (timestamp == null || signature == null || nonce == null) {
      throw ApiFailure(401, Codes.badSignature, 'Missing signature headers');
    }
    final ts = int.tryParse(timestamp);
    if (ts == null) {
      throw ApiFailure(401, Codes.badTimestamp, 'Malformed timestamp');
    }
    final now = serverNow.millisecondsSinceEpoch;
    if ((now - ts).abs() > tolerance.inMilliseconds) {
      throw ApiFailure(401, Codes.badTimestamp, 'Timestamp outside tolerance');
    }

    final message = <String>[
      'FB-HMAC-SHA256-V2',
      method.toUpperCase(),
      path,
      timestamp,
      nonce,
      canonicalUriQuery(query),
      canonicalBody(rawBody),
    ].join('\n');
    final expected =
        Hmac(sha256, secret).convert(utf8.encode(message)).toString();
    if (!_constantTimeEquals(expected, signature)) {
      throw ApiFailure(401, Codes.badSignature, 'Signature mismatch');
    }

    // Only a correctly signed request uses up its nonce, so a forged one
    // can't block the real one.
    _nonces.removeWhere((_, t) => (now - t).abs() > 2 * tolerance.inMilliseconds);
    if (_nonces.containsKey(nonce)) {
      throw ApiFailure(401, Codes.replayedNonce, 'Nonce already used');
    }
    _nonces[nonce] = ts;
  }

  /// The v2 canonical query: sorted names; one value -> that string,
  /// repeated name -> sorted list of strings; '' when there is no query.
  String canonicalUriQuery(Map<String, List<String>> query) {
    if (query.isEmpty) return '';
    final names = query.keys.toList()..sort();
    return jsonEncode(<String, Object>{
      for (final n in names)
        n: query[n]!.length == 1
            ? query[n]!.single
            : (List<String>.of(query[n]!)..sort()),
    });
  }

  void reset() => _nonces.clear();

  /// Canonical body exactly as the client builds it.
  String canonicalBody(String rawBody) {
    if (rawBody.isEmpty) return '';
    final dynamic decoded;
    try {
      decoded = jsonDecode(rawBody);
    } on FormatException {
      return '';
    }
    if (decoded is Map) return jsonEncode(recursiveSort(decoded));
    if (decoded is List) {
      return jsonEncode(decoded.map<dynamic>(recursiveSort).toList());
    }
    return '';
  }

  /// The wire only carries strings, but the client signs typed values
  /// (`page: 1` ⇒ `1`, not `"1"`). Try the raw form and a coerced form.
  List<String> _queryCandidates(Map<String, List<String>> query) {
    if (query.isEmpty) return const <String>[''];
    String build(dynamic Function(String) coerce) {
      final keys = query.keys.toList()..sort();
      return jsonEncode(<String, dynamic>{
        for (final k in keys)
          k: normalizeValue(
            query[k]!.length == 1
                ? coerce(query[k]!.single)
                : query[k]!.map<dynamic>(coerce).toList(),
          ),
      });
    }

    return <String>{
      build((s) => s),
      build((s) {
        final i = int.tryParse(s);
        if (i != null) return i;
        final d = double.tryParse(s);
        if (d != null) return d;
        if (s == 'true') return true;
        if (s == 'false') return false;
        return s;
      }),
    }.toList();
  }

  dynamic normalizeValue(dynamic v) {
    if (v is double && v == v.truncateToDouble()) return v.toInt();
    if (v is List) {
      final normalized = v.map<dynamic>(normalizeValue).toList();
      if (normalized.every((e) => e is String || e is num)) {
        normalized.sort((a, b) => a.toString().compareTo(b.toString()));
      }
      return normalized;
    }
    return v;
  }

  dynamic recursiveSort(dynamic item, [int depth = 0]) {
    if (depth > _maxDepth) return '[MAX_DEPTH]';
    if (item == null) return null;
    if (item is Map) {
      final keys = item.keys.map((k) => k.toString()).toList()..sort();
      return <String, dynamic>{
        for (final k in keys) k: recursiveSort(item[k], depth + 1),
      };
    }
    if (item is List) {
      return item.map<dynamic>((e) => recursiveSort(e, depth + 1)).toList();
    }
    return normalizeValue(item);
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
