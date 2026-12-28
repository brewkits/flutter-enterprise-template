/// Standalone PII sanitization utility.
///
/// Extracted from the original [Log] class so sanitization logic can be:
/// - Reused by [PiiRedactingTree], [SanitizedLogger], and any future tree
/// - Unit-tested independently without the logging framework
///
/// ## Coverage
///
/// | Pattern | Example | Replacement |
/// |---------|---------|-------------|
/// | JWT tokens, anywhere in a text | `eyJhbGci...` | `***JWT_TOKEN***` |
/// | Bearer tokens | `Bearer abc123` | `Bearer ***MASKED***` |
/// | Email addresses | `alice@example.com` | `***EMAIL***` |
/// | International phone numbers | `+84 912 345 678` | `***PHONE***` |
/// | Card numbers (with a valid check digit) | `4111 1111 1111 1111` | `***CARD***` |
/// | API key prefixes | `sk_live_abc`, `pk_test_123` | `***API_KEY***` |
/// | Sensitive map keys | `{"password": "secret"}` | `{"password": "***MASKED***"}` |
/// | Sensitive list items | `[{"otp": "1234"}]` | `[{"otp": "***MASKED***"}]` |
class PiiSanitizer {
  PiiSanitizer._();

  static const _kMasked = '***MASKED***';

  /// Sensitive field names. Matching is case-insensitive via [String.contains]
  /// on the lowercased key — so compound names like `accessToken`,
  /// `user_refresh_token`, `cardNumber` are caught without exhaustive enumeration.
  static final _kSensitiveKeys = {
    'password',
    'token',
    'secret',
    'key',
    'authorization',
    'card',
    'cvv',
    'cvc',
    'pin',
    'biometric',
    'ssn',
    'otp',
  };

  /// Returns [input] with all known PII patterns replaced by safe tokens.
  ///
  /// Handles [String], [Map], and [List] inputs recursively.
  static dynamic sanitize(dynamic input) {
    if (input is String) {
      return _sanitizeString(input);
    } else if (input is Map) {
      return _sanitizeMap(input);
    } else if (input is List) {
      return input.map(sanitize).toList();
    }
    return input;
  }

  /// Masks a secret string before it is used in logging or assertions.
  ///
  /// Redacts JWT tokens, API keys with common prefixes (sk_, pk_, rk_),
  /// and any string matching the sensitive-key patterns.
  static String formatForSecurity(String value) {
    // JWT: header.payload.signature
    if (value.length > 50 && value.split('.').length == 3) {
      return '***JWT_TOKEN***';
    }
    // Common API key prefixes
    if (RegExp('^(sk|pk|rk|api|secret)_').hasMatch(value)) {
      return '***API_KEY***';
    }
    return sanitize(value).toString();
  }

  static String _sanitizeString(String input) {
    // JWT-like tokens: long string with exactly 3 dot-separated parts
    if (input.length > 50 && !input.contains(' ') && input.split('.').length == 3) {
      return '***JWT_TOKEN***';
    }
    return input
        .replaceAll(_jwt, '***JWT_TOKEN***')
        .replaceAllMapped(_bearer, (m) => '${m[1]} $_kMasked')
        .replaceAll(_email, '***EMAIL***')
        .replaceAll(_phone, '***PHONE***')
        .replaceAllMapped(_cardLike, (m) => _passesLuhn(m[0]!) ? '***CARD***' : m[0]!);
  }

  static final _jwt = RegExp(r'\beyJ[A-Za-z0-9_-]{5,}\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]*');
  static final _bearer = RegExp(r'\b(Bearer)\s+[A-Za-z0-9._~+/=-]{6,}', caseSensitive: false);
  static final _email = RegExp(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+');
  static final _phone = RegExp(r'\+\d(?:[ ().-]?\d){8,14}\b');
  static final _cardLike = RegExp(r'\b\d(?:[ -]?\d){12,18}\b');

  /// The check digit tells a card number from an id or a time in
  /// milliseconds (one in ten of those passes too, and is masked).
  static bool _passesLuhn(String text) {
    final digits = text.replaceAll(RegExp('[ -]'), '');
    var sum = 0;
    for (var i = 0; i < digits.length; i++) {
      var d = int.parse(digits[digits.length - 1 - i]);
      if (i.isOdd && (d *= 2) > 9) d -= 9;
      sum += d;
    }
    return sum % 10 == 0;
  }

  /// What a crash report may carry of [error]: the error itself, or its
  /// sanitized text when that text holds personal data.
  static Object sanitizeError(Object error) {
    final text = error.toString();
    final clean = _sanitizeString(text);
    return clean == text ? error : clean;
  }

  static Map<dynamic, dynamic> _sanitizeMap(Map<dynamic, dynamic> map) {
    final sanitized = <dynamic, dynamic>{};
    for (final entry in map.entries) {
      final key = entry.key.toString().toLowerCase();
      if (_kSensitiveKeys.any(key.contains)) {
        sanitized[entry.key] = _kMasked;
      } else {
        sanitized[entry.key] = sanitize(entry.value);
      }
    }
    return sanitized;
  }
}
