import 'dart:async';

import 'package:core_domain/constants/enum/api_code.dart';
import 'package:core_domain/result/app_failure.dart';
import 'package:core_error/core_error.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('failureFrom', () {
    test('a known server code is translated by the UI, not shown raw', () {
      final f = failureFrom(
        ApiException(message: 'Not found', code: ApiCode.notFound, httpCode: 404),
      );
      expect(f, isA<ServerFailure>());
      expect(f.code, ApiCode.notFound);
      expect(f.message, isEmpty);
      expect((f as ServerFailure).statusCode, '404');
    });

    test('no server code: the HTTP status picks one', () {
      expect(failureFrom(ApiException(message: '', httpCode: 404)).code, ApiCode.notFound);
      expect(failureFrom(ApiException(message: '', httpCode: 409)).code, ApiCode.conflict);
      expect(failureFrom(ApiException(message: '', httpCode: 429)).code, ApiCode.tooManyRequests);
      expect(failureFrom(ApiException(message: '', httpCode: 503)).code, ApiCode.serviceUnavailable);
      expect(failureFrom(ApiException(message: '', httpCode: 500)).code, ApiCode.internalError);
    });

    test("an unknown server code keeps the server's message", () {
      final f = failureFrom(
        ApiException(message: 'Sold out', code: ApiCode.fromValue('shop.001'), httpCode: 422),
      );
      expect(f.code!.code, 'shop.001');
      expect(f.message, 'Sold out');
    });

    // Regression (N1): a wrong password at login is a 401 from a public
    // endpoint. Mapping every 401 to AuthFailure would log the user out.
    test('a 401 from a public endpoint is not a session teardown', () {
      final f = failureFrom(
        ApiException(message: 'Invalid credentials', code: ApiCode.userNotExisted, httpCode: 401),
      );
      expect(f, isA<ServerFailure>());
      expect(f.code, ApiCode.userNotExisted);
    });

    test('the interceptor giving up on the session ends it', () {
      expect(failureFrom(UnauthorizedException()), isA<AuthFailure>());
      expect(
        failureFrom(ApiException(message: '', code: ApiCode.sessionExpired)),
        isA<AuthFailure>(),
      );
    });

    test('network problems are NetworkFailure with a code', () {
      for (final e in <Object>[
        ApiException(message: '', code: ApiCode.networkError),
        const NoConnectivityException(),
        TimeoutException('slow'),
      ]) {
        final f = failureFrom(e);
        expect(f, isA<NetworkFailure>(), reason: '$e');
        expect(f.code, ApiCode.networkError);
      }
    });

    test('queued, circuit open and certificate mismatch', () {
      final q = failureFrom(const QueuedOfflineException(idempotencyKey: 'k'));
      expect(q, isA<QueuedFailure>());
      expect(q.code, ApiCode.queuedOffline);
      expect((q as QueuedFailure).idempotencyKey, 'k');

      expect(failureFrom(CircuitOpenException('api')).code, ApiCode.serviceUnavailable);

      final s = failureFrom(const SslPinningException(host: 'api', fingerprint: 'x'));
      expect(s, isA<SecurityFailure>());
      expect(s.code, ApiCode.sslPinningFailed);
    });

    // Regression (N1/N2): toString() of an exception or Error reached the UI.
    test('anything else is Unexpected with no developer text', () {
      for (final e in <Object>[
        Exception('secret internals'),
        const FormatException('bad json'),
        TypeError(),
        StateError('bug'),
      ]) {
        final f = failureFrom(e);
        expect(f, isA<UnexpectedFailure>());
        expect(f.message, isEmpty);
        expect(f.originalError, same(e));
      }
    });

    test('an AppFailure passes through unchanged', () {
      const f = BusinessFailure(message: 'x');
      expect(failureFrom(f), same(f));
    });
  });
}
