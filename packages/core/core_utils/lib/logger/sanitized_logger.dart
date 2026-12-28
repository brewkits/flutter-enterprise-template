import 'dart:convert';

import 'package:core_utils/log_util.dart';

class SanitizedLogger {
  SanitizedLogger._();

  /// JSON body keys whose values must be redacted in logs.
  ///
  /// Matching is case-insensitive substring: `accessToken`, `user_token`,
  /// `user_email_address` are all caught automatically.
  static const _sensitiveJsonKeys = [
    // Auth / credentials
    'password',
    'token',
    'bearer',
    'authorization',
    'access_token',
    'refresh_token',
    'api_key',
    'secret',
    'private_key',
    'otp',
    'cvv',
    'card_number',
    'pin',
    // PII — personally identifiable information (GDPR)
    'email',
    'phone',
    'address',
    'ssn',
    'fullname',
    'full_name',
    'first_name',
    'last_name',
    'national_id',
    'id_card',
    'id_number',
    'date_of_birth',
    'birth_date',
    'passport',
  ];

  /// HTTP header names whose values must be redacted in logs.
  ///
  /// This is the single source of truth — Dio2CurlInterceptor redacts against
  /// the same list. They used to be maintained separately and drifted: the curl
  /// one listed `x-hmac-signature`, a header no code sets, while the real
  /// `X-Signature` and `X-Device-ID` went out in clear text.
  ///
  /// Those two matter together. HeaderInterceptor's own comment accepts
  /// `X-Api-Key` travelling in plain text on the grounds that forging a request
  /// also needs the timestamp and device-ID components of the HMAC — which only
  /// holds while those are not sitting in a log line next to it.
  ///
  /// Lowercase; compared against a lowercased header name.
  static const sensitiveHeaderKeys = [
    'authorization',
    'x-api-key',
    'x-client-secret',
    'x-signature',
    'x-device-id',
    'cookie',
    'set-cookie',
  ];

  static const _redacted = '***[REDACTED]***';

  // ── Public API ───────────────────────────────────────────────────────────

  /// Maximum message length subjected to full JSON-walk sanitization.
  ///
  /// JSON walk is O(n) and runs synchronously on the UI thread. A 2 000-line
  /// API response (~50 KB) would block the frame budget and cause visible
  /// jank. Messages beyond this threshold get the fast header/Bearer-only pass
  /// and a `[LOG_TRUNCATED]` suffix instead of full JSON redaction — sensitive
  /// keys in the truncated portion are not redacted, but debug logs of that
  /// size should not contain secrets in the first place.
  static const int _kMaxSanitizeLength = 8 * 1024; // 8 KB

  /// Returns [message] with all sensitive values replaced by [_redacted].
  ///
  /// Sanitization is applied in three passes:
  ///
  /// 1. **Bearer tokens** — fast regex that does not depend on JSON structure.
  /// 2. **HTTP headers** — `key: value` lines emitted by PrettyDioLogger.
  /// 3. **JSON body** — the message is scanned for embedded JSON objects;
  ///    each block is parsed, walked recursively, and re-encoded. Skipped
  ///    when the message exceeds [_kMaxSanitizeLength] to avoid UI-thread jank.
  static String sanitize(String message) {
    // Fast header and bearer pass runs on the full message (regex is cheap).
    var out = message;

    // 1. Redact HTTP header lines (PrettyDioLogger format: "key: value")
    for (final key in sensitiveHeaderKeys) {
      out = out.replaceAllMapped(
        RegExp('($key\\s*:\\s*)[^\\r\\n]+', caseSensitive: false),
        (m) => '${m.group(1)}$_redacted',
      );
    }

    // 2. Redact Bearer tokens in any remaining positions
    out = out.replaceAllMapped(
      RegExp(r'Bearer\s+\S+', caseSensitive: false),
      (m) => 'Bearer $_redacted',
    );

    // 3. `key: value` pairs outside a parseable JSON object: PrettyDioLogger
    //    prints bodies one field per line (`║   "password": "x",`), and maps
    //    flattened by toString() look like `{email: a@b.c, name: x}`. The
    //    JSON walk below never sees a whole object in either case.
    out = _redactSensitiveBlocks(out);
    out = _redactKeyValuePairs(out);

    // 4. JSON-aware redaction — only for messages within the size budget.
    if (out.length <= _kMaxSanitizeLength) {
      out = _redactJsonInMessage(out);
    } else {
      // Truncate and apply JSON redaction only to the safe-size prefix so the
      // most important (earlier) log content is still sanitized.
      final prefix = out.substring(0, _kMaxSanitizeLength);
      out =
          '${_redactJsonInMessage(prefix)}… [LOG_TRUNCATED: ${out.length} chars]';
    }

    return out;
  }

  /// Matches `key: value` and `"key": value`. The value is a quoted string
  /// or a run of characters up to `,`, `}`, `]` or the end of the line.
  static final _keyValuePattern = RegExp(
    r'''(["']?)([A-Za-z_][A-Za-z0-9_.\-]*)\1(\s*[:=]\s*)("(?:[^"\\]|\\.)*"|'(?:[^'\\]|\\.)*'|[^,}\]\r\n]*)''',
  );

  static final _blockStartPattern = RegExp(
    r'''(["']?)([A-Za-z_][A-Za-z0-9_.\-]*)\1\s*[:=]\s*([{\[])''',
  );

  /// Redacts the whole `{…}` / `[…]` that follows a sensitive key on the same
  /// line, e.g. `"address": {street: 1 Main St, city: X}` (a small map that
  /// PrettyDioLogger flattens with toString()).
  static String _redactSensitiveBlocks(String message) {
    var out = message;
    var from = 0;
    while (true) {
      RegExpMatch? m;
      for (final candidate in _blockStartPattern.allMatches(out, from)) {
        if (isSensitiveKey(candidate[2]!)) {
          m = candidate;
          break;
        }
      }
      if (m == null) break;
      final open = m.end - 1;
      final close = _matchingBracket(out, open);
      if (close == -1) break; // Block continues on later lines.
      const replacement = '"$_redacted"';
      out = out.substring(0, open) + replacement + out.substring(close + 1);
      from = open + replacement.length;
    }
    return out;
  }

  static int _matchingBracket(String s, int open) {
    var depth = 0;
    for (var i = open; i < s.length; i++) {
      final ch = s[i];
      if (ch == '{' || ch == '[') depth++;
      if (ch == '}' || ch == ']') {
        depth--;
        if (depth == 0) return i;
      }
    }
    return -1;
  }

  static String _redactKeyValuePairs(String message) {
    return message.replaceAllMapped(_keyValuePattern, (m) {
      final key = m[2]!;
      final value = m[4]!;
      if (!_isSensitiveKey(key) || value.trim().isEmpty) return m[0]!;
      // Already redacted by the header or Bearer pass.
      if (value.contains('***[REDACTED')) return m[0]!;
      // An opening brace or bracket starts a nested block; its fields are
      // handled one by one (see [SanitizingLinePrinter]).
      final trimmed = value.trim();
      if (trimmed == '{' || trimmed == '[') return m[0]!;
      // Keep JSON valid when the key was quoted (`"pin": 1234`).
      final quote = value.startsWith('"') || m[1] == '"' ? '"' : '';
      return '${m[1]}$key${m[1]}${m[3]}$quote$_redacted$quote';
    });
  }

  /// Sanitizes [object] and routes it through [Log.d].
  static void log(Object object) {
    Log.d(sanitize(object.toString()), name: 'Dio Network');
  }

  // ── JSON walk ────────────────────────────────────────────────────────────

  /// Scans [message] for all top-level `{…}` blocks, redacts each one that
  /// parses as a valid JSON object, and splices the sanitized JSON back.
  ///
  /// Handles multiple separate JSON objects in a single log line (e.g. when a
  /// logger prefixes request and response on the same line). Brace-depth
  /// tracking ensures nested objects are treated as a single block, not split.
  ///
  /// Blocks that do not parse as valid JSON are left unchanged — the Bearer
  /// and header passes still ran before this method.
  static String _redactJsonInMessage(String message) {
    var result = message;
    var offset = 0;

    while (offset < result.length) {
      final start = result.indexOf('{', offset);
      if (start == -1) break;

      // Walk forward tracking brace depth to find the matching '}'.
      var depth = 0;
      var end = -1;
      for (var i = start; i < result.length; i++) {
        final ch = result[i];
        if (ch == '{') {
          depth++;
        } else if (ch == '}') {
          depth--;
          if (depth == 0) {
            end = i;
            break;
          }
        }
      }

      if (end == -1) break; // Unmatched '{' — stop scanning.

      final jsonSlice = result.substring(start, end + 1);
      try {
        final decoded = jsonDecode(jsonSlice);
        final redactedJson = jsonEncode(redactValue(decoded));
        result =
            result.substring(0, start) +
            redactedJson +
            result.substring(end + 1);
        offset = start + redactedJson.length;
      } on Exception catch (_) {
        // Not valid JSON — skip past this block and keep scanning.
        offset = end + 1;
      }
    }

    return result;
  }

  /// Recursively walks [value] and replaces the value of any sensitive key
  /// with [_redacted].
  ///
  /// - `Map` entries are walked; sensitive keys are replaced regardless of
  ///   whether their value is a String, number, boolean, or null.
  /// - `List` elements are walked so nested arrays are also covered.
  /// - Leaf scalars (String, int, double, bool, null) are returned as-is.
  static dynamic redactValue(dynamic value) {
    if (value is Map) {
      return <String, dynamic>{
        for (final entry in value.entries)
          entry.key.toString(): _isSensitiveKey(entry.key.toString())
              ? _redacted
              : redactValue(entry.value),
      };
    }
    if (value is List) {
      return value.map(redactValue).toList();
    }
    return value;
  }

  /// Short keys that are matched as a whole word only. As substrings they
  /// hit ordinary field names (`shipping`, `pinned`, `spinner` for `pin`),
  /// which hid useful values from logs.
  static const _wholeWordKeys = {'pin', 'otp', 'cvv', 'ssn'};

  /// Returns `true` when [key] matches any entry in [_sensitiveJsonKeys].
  ///
  /// Case-insensitive substring match so compound names like `accessToken`
  /// and `user_refresh_token` are caught without exhaustive enumeration.
  /// The short keys in [_wholeWordKeys] must be a whole word of the name
  /// (`pin`, `pin_code`, `newPin`, `pins`), not part of a longer word.
  static bool isSensitiveKey(String key) {
    final lower = key.toLowerCase();
    List<String>? words;
    for (final sensitive in _sensitiveJsonKeys) {
      if (_wholeWordKeys.contains(sensitive)) {
        words ??= _words(key);
        if (words.contains(sensitive) || words.contains('${sensitive}s')) {
          return true;
        }
      } else if (lower.contains(sensitive)) {
        return true;
      }
    }
    return false;
  }

  static bool _isSensitiveKey(String key) => isSensitiveKey(key);

  /// Splits `newPinCode`, `new_pin_code`, `x-pin` and `APIPin` into lowercase
  /// words.
  static List<String> _words(String key) {
    final spaced = key
        .replaceAllMapped(RegExp('([a-z0-9])([A-Z])'), (m) => '${m[1]}_${m[2]}')
        .replaceAllMapped(RegExp('([A-Z])([A-Z][a-z])'), (m) => '${m[1]}_${m[2]}');
    return spaced
        .toLowerCase()
        .split(RegExp('[^a-z0-9]+'))
        .where((w) => w.isNotEmpty)
        .toList();
  }
}

/// A `logPrint` for PrettyDioLogger that redacts sensitive fields even though
/// PrettyDioLogger prints a body one line at a time.
///
/// [SanitizedLogger.sanitize] only sees one line per call, so on its own it
/// cannot redact:
/// * the fields inside a sensitive object or list (`"address": {` … `}`),
/// * the continuation lines of a long sensitive value (a JWT split over
///   several lines),
/// * a long sensitive header printed as `╟ Authorization: ` followed by
///   `║ <chunk>` lines.
///
/// This printer keeps just enough state to redact those lines too.
/// PrettyDioLogger prints each request or response block synchronously, so
/// lines of different requests never interleave.
class SanitizingLinePrinter {
  SanitizingLinePrinter([void Function(Object) sink = SanitizedLogger.log])
    : _sink = sink;

  final void Function(Object) _sink;

  static const _redacted = '***[REDACTED]***';
  static final _keyLine = RegExp(
    r'^([║╟])(\s*)"?([A-Za-z_][A-Za-z0-9_.\-]*)"?:\s?(.*)$',
  );

  int? _blockIndent;
  int? _continuationIndent;
  bool _headerContinuation = false;

  void call(Object object) {
    final line = object.toString();
    final indent = _indentOf(line);

    if (_blockIndent != null) {
      final body = line.length > 1 ? line.substring(1).trimLeft() : '';
      final closes = body.startsWith('}') || body.startsWith(']');
      if (line.startsWith('║') && !(closes && indent <= _blockIndent!)) {
        _sink('║${' ' * indent}$_redacted');
        return;
      }
      _blockIndent = null;
    }

    if (_headerContinuation) {
      if (line.startsWith('║ ')) {
        _sink('║ $_redacted');
        return;
      }
      _headerContinuation = false;
    }

    if (_continuationIndent != null) {
      if (line.startsWith('║') &&
          indent > _continuationIndent! &&
          _keyLine.firstMatch(line) == null) {
        _sink('║${' ' * indent}$_redacted');
        return;
      }
      _continuationIndent = null;
    }

    final m = _keyLine.firstMatch(line);
    if (m != null && SanitizedLogger.isSensitiveKey(m[3]!)) {
      final rest = m[4]!.trim();
      if (rest == '{' || rest == '[') {
        _blockIndent = indent;
      } else if (m[1] == '╟' && rest.isEmpty) {
        _headerContinuation = true;
      } else {
        _continuationIndent = indent;
      }
    }

    _sink(SanitizedLogger.sanitize(line));
  }

  /// Spaces after the leading box-drawing character.
  static int _indentOf(String line) {
    if (line.isEmpty) return 0;
    final body = line.substring(1);
    return body.length - body.trimLeft().length;
  }
}
