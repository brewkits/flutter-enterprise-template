import 'package:core_utils/logger/pii_sanitizer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PiiSanitizer.sanitize', () {
    test('masks sensitive fields in Map', () {
      final input = {
        'username': 'alice',
        'password': 'secret_password_123',
        'token': 'bearer.eyj123456',
        'meta': {'info': 'public'},
      };

      final sanitized = PiiSanitizer.sanitize(input) as Map;

      expect(sanitized['username'], 'alice');
      expect(sanitized['password'], '***MASKED***');
      expect(sanitized['token'], '***MASKED***');
      expect((sanitized['meta'] as Map)['info'], 'public');
    });

    test('masks sensitive fields in nested List/Map', () {
      final input = [
        {'id': 1, 'otp': '123456'},
        {'id': 2, 'pin': '0000'},
      ];

      final sanitized = PiiSanitizer.sanitize(input) as List;

      expect((sanitized[0] as Map)['otp'], '***MASKED***');
      expect((sanitized[1] as Map)['pin'], '***MASKED***');
    });

    test('masks potential JWT strings', () {
      const jwt =
          'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIxMjM0NTY3ODkwIiwibmFtZSI6IkpvaG4gRG9lIiwiaWF0IjoxNTE2MjM5MDIyfQ.SflKxwRJSMeKKF2QT4fwpMeJf36POk6yJV_adQssw5c';

      final sanitized = PiiSanitizer.sanitize(jwt);
      expect(sanitized, '***JWT_TOKEN***');
    });

    test('passes through non-sensitive strings unchanged', () {
      expect(PiiSanitizer.sanitize('hello world'), 'hello world');
    });

    test('passes through non-sensitive Map values', () {
      final input = {'name': 'Alice', 'age': 30};
      final sanitized = PiiSanitizer.sanitize(input) as Map;
      expect(sanitized['name'], 'Alice');
      expect(sanitized['age'], 30);
    });

    test('masks personal data in the middle of a text', () {
      const jwt = 'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjMifQ.c2lnbmF0dXJl';
      for (final (text, expected) in [
        ('no answer for alice@example.com, retrying', 'no answer for ***EMAIL***, retrying'),
        ('refresh of $jwt failed. See v1.2.3', 'refresh of ***JWT_TOKEN*** failed. See v1.2.3'),
        ('sent Authorization: Bearer abc123def', 'sent Authorization: Bearer ***MASKED***'),
        ('SMS to +84 912 345 678 refused', 'SMS to ***PHONE*** refused'),
        ('card 4111 1111 1111 1111 declined', 'card ***CARD*** declined'),
      ]) {
        expect(PiiSanitizer.sanitize(text), expected);
      }
    });

    test('leaves ids, times and versions readable', () {
      for (final text in ['order 1234567890123 at 1735689600001', 'GET /v1/orders/42 -> 503', 'build 1.0.0+12', 'a.b@c']) {
        expect(PiiSanitizer.sanitize(text), text);
      }
    });

    test('an error keeps its type unless its text gives something away', () {
      final clean = StateError('closed');
      expect(PiiSanitizer.sanitizeError(clean), same(clean));
      expect(PiiSanitizer.sanitizeError(Exception('bob@example.com')), 'Exception: ***EMAIL***');
    });

    test('handles null and primitives', () {
      expect(PiiSanitizer.sanitize(null), null);
      expect(PiiSanitizer.sanitize(42), 42);
      expect(PiiSanitizer.sanitize(true), true);
    });

    test('masks compound key names via substring match', () {
      final input = {
        'accessToken': 'abc123',
        'user_authorization': 'xyz789',
        'credit_card_number': '4111111111111111',
      };

      final sanitized = PiiSanitizer.sanitize(input) as Map;
      expect(sanitized['accessToken'], '***MASKED***');
      expect(sanitized['user_authorization'], '***MASKED***');
      expect(sanitized['credit_card_number'], '***MASKED***');
    });

    test('handles deeply nested structures', () {
      final input = {
        'user': {
          'profile': {
            'settings': {
              'api_key': 'secret_key_123',
              'theme': 'dark',
            },
          },
        },
      };

      final sanitized = PiiSanitizer.sanitize(input) as Map;
      final settings =
          (sanitized['user'] as Map)['profile'] as Map;
      final innerSettings = settings['settings'] as Map;
      expect(innerSettings['api_key'], '***MASKED***');
      expect(innerSettings['theme'], 'dark');
    });

    test('does not mask short strings with dots', () {
      // A short string with dots should NOT be treated as JWT
      expect(PiiSanitizer.sanitize('v1.2.3'), 'v1.2.3');
    });
  });

  group('PiiSanitizer.formatForSecurity', () {
    test('redacts JWT tokens', () {
      const jwt =
          'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIxMjM0NTY3ODkwIiwibmFtZSI6IkpvaG4gRG9lIiwiaWF0IjoxNTE2MjM5MDIyfQ.SflKxwRJSMeKKF2QT4fwpMeJf36POk6yJV_adQssw5c';
      expect(PiiSanitizer.formatForSecurity(jwt), '***JWT_TOKEN***');
    });

    test('redacts API key prefixes', () {
      expect(PiiSanitizer.formatForSecurity('sk_live_abc123'), '***API_KEY***');
      expect(PiiSanitizer.formatForSecurity('pk_test_xyz'), '***API_KEY***');
      expect(PiiSanitizer.formatForSecurity('rk_prod_key'), '***API_KEY***');
      expect(PiiSanitizer.formatForSecurity('api_key_123'), '***API_KEY***');
      expect(
          PiiSanitizer.formatForSecurity('secret_key_abc'), '***API_KEY***');
    });

    test('passes through normal strings', () {
      expect(PiiSanitizer.formatForSecurity('hello world'), 'hello world');
      expect(PiiSanitizer.formatForSecurity('12345'), '12345');
    });
  });
}
