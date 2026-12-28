import 'package:core_domain/constants/enum/api_code.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // ── ApiCode ──────────────────────────────────────────────────────────────

  group('ApiCode', () {
    test('fromValue returns known constant for registered codes', () {
      expect(ApiCode.fromValue('auth.001'), ApiCode.userNotExisted);
      expect(ApiCode.fromValue('auth.005'), ApiCode.sessionExpired);
      expect(ApiCode.fromValue('auth.006'), ApiCode.invalidConfirmationCode);
      expect(ApiCode.fromValue('auth.401'), ApiCode.jwtInvalidOrExpired);
      expect(ApiCode.fromValue('auth.429'), ApiCode.tooManyRequests);
      expect(ApiCode.fromValue('para.001'), ApiCode.invalidParameters);
      expect(ApiCode.fromValue('syst.400'), ApiCode.badRequest);
      expect(ApiCode.fromValue('syst.401'), ApiCode.unauthorized);
      expect(ApiCode.fromValue('syst.403'), ApiCode.forbidden);
      expect(ApiCode.fromValue('syst.404'), ApiCode.notFound);
      expect(ApiCode.fromValue('syst.422'), ApiCode.unprocessableEntity);
      expect(ApiCode.fromValue('syst.500'), ApiCode.internalError);
      expect(ApiCode.fromValue('syst.503'), ApiCode.serviceUnavailable);
      expect(ApiCode.fromValue('netw.000'), ApiCode.networkError);
    });

    test('fromValue returns known constants for client-side security codes', () {
      expect(ApiCode.fromValue('secu.001'), ApiCode.integrityCheckFailed);
      expect(ApiCode.fromValue('bio.001'), ApiCode.biometricNotSetUp);
      expect(ApiCode.integrityCheckFailed.isUnknown, isFalse);
      expect(ApiCode.biometricNotSetUp.isUnknown, isFalse);
    });

    test('fromValue returns null when value is null', () {
      expect(ApiCode.fromValue(null), isNull);
    });

    test('fromValue wraps unknown code instead of returning null', () {
      final code = ApiCode.fromValue('unknown.999');
      expect(code, isNotNull);
      expect(code!.code, 'unknown.999');
    });

    test('isUnknown is false for known constants', () {
      expect(ApiCode.notFound.isUnknown, isFalse);
      expect(ApiCode.internalError.isUnknown, isFalse);
    });

    test('isUnknown is true for an unknown code', () {
      final code = ApiCode.fromValue('xx.000')!;
      expect(code.isUnknown, isTrue);
    });

    test('equality: same code string are equal', () {
      final a = ApiCode.fromValue('syst.404');
      final b = ApiCode.fromValue('syst.404');
      expect(a, equals(b));
      expect(a, ApiCode.notFound);
    });

    test('equality: different code strings are not equal', () {
      expect(ApiCode.notFound, isNot(ApiCode.badRequest));
    });

    test('hashCode is consistent with equality', () {
      final a = ApiCode.fromValue('syst.404');
      final b = ApiCode.fromValue('syst.404');
      expect(a.hashCode, b.hashCode);
    });

    test('duplicateError is a known code', () {
      expect(ApiCode.fromValue('reso.001'), same(ApiCode.duplicateError));
      expect(ApiCode.duplicateError.isUnknown, isFalse);
    });

    test('codes from the previous project are no longer known', () {
      for (final legacy in ['cont.001', 'navi.001', 'driv.009']) {
        expect(ApiCode.fromValue(legacy)!.isUnknown, isTrue, reason: legacy);
      }
    });
  });
}
