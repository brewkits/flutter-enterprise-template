import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'envelope.dart';

class IdempotencyRecord {
  IdempotencyRecord({required this.fingerprint});

  final String fingerprint;
  bool inProgress = true;
  int? status;
  Map<String, dynamic>? body;
}

/// Server-side idempotency: the same (user, key) pair returns the originally
/// stored response and never re-executes the handler. A key reused with a
/// DIFFERENT request is rejected (422), and a key whose first attempt is still
/// running is answered with 409 so the client backs off and retries.
class IdempotencyStore {
  final Map<String, IdempotencyRecord> _records = <String, IdempotencyRecord>{};

  int replays = 0;

  static String fingerprint(String method, String path, String body) =>
      sha256.convert(utf8.encode('$method $path $body')).toString();

  /// Returns an existing completed record to replay, null when the caller now
  /// owns the key and must call [complete]/[abandon]. Throws for conflicts.
  IdempotencyRecord? begin(int userId, String key, String fp) {
    final id = '$userId:$key';
    final existing = _records[id];
    if (existing == null) {
      _records[id] = IdempotencyRecord(fingerprint: fp);
      return null;
    }
    if (existing.fingerprint != fp) {
      throw ApiFailure(
        422,
        Codes.idempotencyKeyReuse,
        'Idempotency key reused with a different request',
      );
    }
    if (existing.inProgress) {
      throw ApiFailure(
        409,
        Codes.idempotencyInProgress,
        'A request with this key is still being processed',
      );
    }
    replays++;
    return existing;
  }

  void complete(int userId, String key, int status, Map<String, dynamic> body) {
    final record = _records['$userId:$key'];
    if (record == null) return;
    record
      ..inProgress = false
      ..status = status
      ..body = body;
  }

  /// Handler failed before producing a stored outcome (e.g. crash): free the
  /// key so a retry can run again.
  void abandon(int userId, String key) => _records.remove('$userId:$key');

  void clear() {
    _records.clear();
    replays = 0;
  }
}
