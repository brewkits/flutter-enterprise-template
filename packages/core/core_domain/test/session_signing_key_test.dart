import 'dart:convert';

import 'package:core_domain/domain/session_signing_key.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final secret = List<int>.generate(32, (i) => i);
  final b64url = base64Url.encode(secret).replaceAll('=', '');

  group('SessionSigningKey.fromTokenPayload', () {
    test('reads id, base64url secret and epoch-seconds expiry', () {
      final key = SessionSigningKey.fromTokenPayload(<String, Object?>{
        'signing_key_id': 'sk_1',
        'signing_key': b64url,
        'signing_key_expires_at': 1800000000,
      })!;
      expect(key.id, 'sk_1');
      expect(key.secret, secret);
      expect(
        key.expiresAt,
        DateTime.fromMillisecondsSinceEpoch(1800000000000, isUtc: true),
      );
    });

    test('accepts standard base64 and an ISO 8601 expiry', () {
      final key = SessionSigningKey.fromTokenPayload(<String, Object?>{
        'signing_key_id': 'sk_2',
        'signing_key': base64.encode(secret),
        'signing_key_expires_at': '2027-01-01T00:00:00Z',
      })!;
      expect(key.secret, secret);
      expect(key.expiresAt, DateTime.utc(2027));
    });

    test('no key, an empty id, bad base64 or a short secret give null', () {
      expect(SessionSigningKey.fromTokenPayload(null), isNull);
      expect(SessionSigningKey.fromTokenPayload(<String, Object?>{}), isNull);
      expect(
        SessionSigningKey.fromTokenPayload(<String, Object?>{
          'signing_key_id': '',
          'signing_key': b64url,
        }),
        isNull,
      );
      expect(
        SessionSigningKey.fromTokenPayload(<String, Object?>{
          'signing_key_id': 'sk',
          'signing_key': '%%%not base64%%%',
        }),
        isNull,
      );
      expect(
        SessionSigningKey.fromTokenPayload(<String, Object?>{
          'signing_key_id': 'sk',
          'signing_key': base64Url.encode(List<int>.filled(8, 1)),
        }),
        isNull,
      );
    });
  });

  group('storage form', () {
    test('encode and decode round-trip', () {
      final key = SessionSigningKey(
        id: 'sk_3',
        secret: secret,
        expiresAt: DateTime.utc(2027, 1, 2, 3),
      );
      final back = SessionSigningKey.decode(key.encode())!;
      expect(back.id, key.id);
      expect(back.secret, key.secret);
      expect(back.expiresAt, key.expiresAt);
    });

    test('garbage decodes to null', () {
      expect(SessionSigningKey.decode(null), isNull);
      expect(SessionSigningKey.decode('not json'), isNull);
      expect(SessionSigningKey.decode('[1,2]'), isNull);
      expect(SessionSigningKey.decode('{"id":"x"}'), isNull);
    });

    test('toString never shows the secret', () {
      final key = SessionSigningKey(id: 'sk_4', secret: secret);
      expect(key.toString(), isNot(contains(b64url)));
      expect(key.toString(), contains('sk_4'));
    });
  });

  test('isExpiredAt uses a leeway before the expiry', () {
    final key = SessionSigningKey(
      id: 'sk',
      secret: secret,
      expiresAt: DateTime.utc(2027, 1, 1, 12),
    );
    expect(key.isExpiredAt(DateTime.utc(2027, 1, 1, 11, 59)), isFalse);
    expect(key.isExpiredAt(DateTime.utc(2027, 1, 1, 11, 59, 45)), isTrue);
    expect(
      SessionSigningKey(id: 'sk', secret: secret).isExpiredAt(DateTime.utc(3000)),
      isFalse,
    );
  });
}
