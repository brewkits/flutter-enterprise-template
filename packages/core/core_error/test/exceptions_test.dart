import 'package:core_domain/constants/enum/api_code.dart';
import 'package:core_error/api_exception.dart';
import 'package:core_error/circuit_open_exception.dart';
import 'package:core_error/error_message.dart';
import 'package:core_error/no_connectivity_exception.dart';
import 'package:core_error/ssl_pinning_exception.dart';
import 'package:core_error/unauthorized_exception.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // ── ApiException ─────────────────────────────────────────────────────────

  group('ApiException', () {
    test('default constructor stores all fields', () {
      final ex = ApiException(
        message: 'Not Found',
        code: ApiCode.notFound,
        httpCode: 404,
        error: 'raw_error',
      );
      expect(ex.message, 'Not Found');
      expect(ex.code, ApiCode.notFound);
      expect(ex.httpCode, 404);
      expect(ex.error, 'raw_error');
    });

    test('fromJson parses all fields', () {
      final json = <String, dynamic>{
        'message': 'Unauthorized',
        'code': 'syst.401',
        'error': null,
        'httpCode': 401,
      };
      final ex = ApiException.fromJson(json);
      expect(ex.message, 'Unauthorized');
      expect(ex.code, ApiCode.unauthorized);
      expect(ex.httpCode, 401);
    });

    test('fromJson with null code returns null code field', () {
      final json = <String, dynamic>{
        'message': 'Error',
        'code': null,
        'error': null,
        'httpCode': 500,
      };
      final ex = ApiException.fromJson(json);
      expect(ex.code, isNull);
    });

    test('toString returns formatted string with message and httpCode', () {
      final ex = ApiException(message: 'Bad Request', httpCode: 400);
      expect(ex.toString(), 'ApiException: Bad Request (HTTP 400)');
    });

    test('toString handles null message and httpCode gracefully', () {
      final ex = ApiException();
      expect(ex.toString(), 'ApiException: null (HTTP null)');
    });

    test('toJson round-trip preserves all fields', () {
      final ex = ApiException(
        message: 'Server Error',
        code: ApiCode.internalError,
        httpCode: 500,
        error: 'details',
      );
      final json = ex.toJson();
      expect(json['message'], 'Server Error');
      expect(json['code'], ApiCode.internalError.code);
      expect(json['httpCode'], 500);
      expect(json['error'], 'details');
    });

    test('implements Exception', () {
      expect(ApiException(), isA<Exception>());
    });
  });

  // ── UnauthorizedException ────────────────────────────────────────────────

  group('UnauthorizedException', () {
    test('extends ApiException', () {
      expect(UnauthorizedException(), isA<ApiException>());
    });

    test('implements Exception', () {
      expect(UnauthorizedException(), isA<Exception>());
    });

    test('toString returns ApiException format', () {
      // UnauthorizedException inherits toString from ApiException.
      expect(
        UnauthorizedException().toString(),
        'ApiException: null (HTTP null)',
      );
    });
  });

  // ── NoConnectivityException ──────────────────────────────────────────────

  group('NoConnectivityException', () {
    test('has default message', () {
      const ex = NoConnectivityException();
      expect(ex.message, isNotEmpty);
    });

    test('accepts custom message', () {
      const ex = NoConnectivityException('Custom message');
      expect(ex.message, 'Custom message');
    });

    test('toString includes message', () {
      const ex = NoConnectivityException('No internet');
      expect(ex.toString(), contains('No internet'));
    });

    test('implements Exception', () {
      expect(const NoConnectivityException(), isA<Exception>());
    });
  });

  // ── CircuitOpenException ─────────────────────────────────────────────────

  group('CircuitOpenException', () {
    test('stores host', () {
      final ex = CircuitOpenException('api.example.com');
      expect(ex.host, 'api.example.com');
    });

    test('toString describes the open circuit', () {
      final ex = CircuitOpenException('api.example.com');
      expect(ex.toString(), contains('api.example.com'));
      expect(ex.toString(), contains('OPEN'));
    });

    test('implements Exception', () {
      expect(CircuitOpenException('host'), isA<Exception>());
    });
  });

  // ── SslPinningException ──────────────────────────────────────────────────

  group('SslPinningException', () {
    const host = 'api.secure.com';
    const fingerprint = 'ABCD1234';

    test('stores host and fingerprint', () {
      const ex = SslPinningException(host: host, fingerprint: fingerprint);
      expect(ex.host, host);
      expect(ex.fingerprint, fingerprint);
    });

    test('toString mentions host and fingerprint', () {
      const ex = SslPinningException(host: host, fingerprint: fingerprint);
      final str = ex.toString();
      expect(str, contains(host));
      expect(str, contains(fingerprint));
    });

    test('implements Exception', () {
      expect(
        const SslPinningException(host: 'h', fingerprint: 'f'),
        isA<Exception>(),
      );
    });
  });

  // ── ErrorMessage ─────────────────────────────────────────────────────────

  group('ErrorMessage', () {
    test('stores message and defaults uiType to toast', () {
      const msg = ErrorMessage(message: 'Something failed');
      expect(msg.message, 'Something failed');
      expect(msg.uiType, ErrorUiType.toast);
      expect(msg.apiCode, isNull);
    });

    test('accepts custom uiType and apiCode', () {
      const msg = ErrorMessage(
        message: 'Confirm deletion?',
        uiType: ErrorUiType.dialog,
        apiCode: ApiCode.notFound,
      );
      expect(msg.uiType, ErrorUiType.dialog);
      expect(msg.apiCode, ApiCode.notFound);
    });

    test('equatable: same values are equal', () {
      const a = ErrorMessage(message: 'err');
      const b = ErrorMessage(message: 'err');
      expect(a, equals(b));
    });

    test('equatable: different messages are not equal', () {
      const a = ErrorMessage(message: 'err1');
      const b = ErrorMessage(message: 'err2');
      expect(a, isNot(equals(b)));
    });

    test('equatable: different uiType are not equal', () {
      const a = ErrorMessage(message: 'err');
      const b = ErrorMessage(message: 'err', uiType: ErrorUiType.dialog);
      expect(a, isNot(equals(b)));
    });
  });
}
