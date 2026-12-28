import 'package:core_utils/log_util.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Log Sanitizer', () {
    test('masks sensitive fields in Map', () {
      final input = {
        'username': 'alice',
        'password': 'secret_password_123',
        'token': 'bearer.eyj123456',
        'meta': {'info': 'public'},
      };

      final sanitized = Log.sanitize(input) as Map;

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

      final sanitized = Log.sanitize(input) as List;

      expect((sanitized[0] as Map)['otp'], '***MASKED***');
      expect((sanitized[1] as Map)['pin'], '***MASKED***');
    });

    test('masks potential JWT strings', () {
      const jwt =
          'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIxMjM0NTY3ODkwIiwibmFtZSI6IkpvaG4gRG9lIiwiaWF0IjoxNTE2MjM5MDIyfQ.SflKxwRJSMeKKF2QT4fwpMeJf36POk6yJV_adQssw5c';

      final sanitized = Log.sanitize(jwt);

      expect(sanitized, '***JWT_TOKEN***');
    });
  });
}
