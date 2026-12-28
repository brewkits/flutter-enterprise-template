import 'package:core_utils/logger/sanitized_logger.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SanitizedLogger Security Test', () {
    test('should REDACT sensitive keys in complex nested JSON', () {
      const input = '''
      {
        "status": "success",
        "data": {
          "user": {
            "name": "John Doe",
            "password": "my_secret_password",
            "token": "bearer_12345",
            "settings": {
              "api_key": "hidden_key_999"
            }
          },
          "nested_list": [
            {"access_token": "token_in_list"},
            {"public_field": "visible"}
          ]
        }
      }
      ''';

      final result = SanitizedLogger.sanitize(input);

      // ASSERTIONS
      expect(result, contains('"password":"***[REDACTED]***"'));
      expect(result, contains('"token":"***[REDACTED]***"'));
      expect(result, contains('"api_key":"***[REDACTED]***"'));
      expect(result, contains('"access_token":"***[REDACTED]***"'));
      expect(result, contains('"public_field":"visible"'));
      expect(result, isNot(contains('my_secret_password')));
      expect(result, isNot(contains('hidden_key_999')));
    });

    test('should REDACT Bearer tokens in headers and strings', () {
      const input = 'Authorization: Bearer my_very_long_secret_token_abc123';
      final result = SanitizedLogger.sanitize(input);
      expect(result, 'Authorization: ***[REDACTED]***');
    });

    test(
      'should REDACT non-string values like null or numbers if they match keys',
      () {
        const input = '{"token": 12345, "password": null}';
        final result = SanitizedLogger.sanitize(input);
        expect(result, contains('"token":"***[REDACTED]***"'));
        expect(result, contains('"password":"***[REDACTED]***"'));
      },
    );

    test('should REDACT PII fields (GDPR)', () {
      const input = '''
      {
        "email": "user@example.com",
        "phone": "+84900000000",
        "full_name": "Nguyen Van A",
        "first_name": "A",
        "last_name": "Nguyen",
        "national_id": "012345678901",
        "date_of_birth": "1990-01-01",
        "otp": "123456",
        "card_number": "4111111111111111",
        "status": "active"
      }
      ''';

      final result = SanitizedLogger.sanitize(input);

      expect(result, contains('"email":"***[REDACTED]***"'));
      expect(result, contains('"phone":"***[REDACTED]***"'));
      expect(result, contains('"full_name":"***[REDACTED]***"'));
      expect(result, contains('"first_name":"***[REDACTED]***"'));
      expect(result, contains('"last_name":"***[REDACTED]***"'));
      expect(result, contains('"national_id":"***[REDACTED]***"'));
      expect(result, contains('"date_of_birth":"***[REDACTED]***"'));
      expect(result, contains('"otp":"***[REDACTED]***"'));
      expect(result, contains('"card_number":"***[REDACTED]***"'));
      expect(result, isNot(contains('user@example.com')));
      expect(result, isNot(contains('+84900000000')));
      // Non-PII field must NOT be redacted
      expect(result, contains('"status":"active"'));
    });

    test('should REDACT compound PII key names via substring match', () {
      const input =
          '{"user_email_address": "x@y.com", "telephone_number": "123"}';
      final result = SanitizedLogger.sanitize(input);
      expect(result, contains('"user_email_address":"***[REDACTED]***"'));
      expect(result, contains('"telephone_number":"***[REDACTED]***"'));
    });

    test(
      'should REDACT all JSON blocks when multiple are present in one message',
      () {
        // PrettyDioLogger can occasionally emit request + response in one segment.
        const input =
            'Request: {"password":"secret1","status":"ok"} '
            'Response: {"token":"abc123","code":200}';
        final result = SanitizedLogger.sanitize(input);

        expect(result, isNot(contains('secret1')));
        expect(result, isNot(contains('abc123')));
        expect(result, contains('"status":"ok"'));
        expect(result, contains('"code":200'));
      },
    );

    test('non-JSON text between JSON blocks is preserved', () {
      const input =
          'Before {"key":"value"} middle text {"password":"s3cr3t"} after';
      final result = SanitizedLogger.sanitize(input);

      expect(result, contains('Before'));
      expect(result, contains('middle text'));
      expect(result, contains('after'));
      expect(result, contains('"key":"value"'));
      expect(result, isNot(contains('s3cr3t')));
    });

    test('message with no JSON is returned unchanged', () {
      const input = 'Plain log line with no JSON content';
      expect(SanitizedLogger.sanitize(input), equals(input));
    });
  });
}
