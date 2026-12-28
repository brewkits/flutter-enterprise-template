import 'package:core_domain/constants/enum/api_code.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_base_core/l10n/localizations.dart';
import 'package:flutter_base_core/services/validation_service.dart';
import 'package:flutter_base_core/utils/validators.dart';
import 'package:flutter_test/flutter_test.dart';

/// One set of rules for every form and use case. A rule answers with an
/// ApiCode, never with text: the form shows it in the user's language
/// (messageIn), the use case returns it in a BusinessFailure.
void main() {
  group('email', () {
    test('accepts real addresses, trimmed', () {
      expect(ValidationService.email('user@example.com').isValid, isTrue);
      expect(ValidationService.email('user@mail.example.co.jp').isValid, isTrue);
      expect(ValidationService.email('  user@example.com ').isValid, isTrue);
    });

    test('says whether it is missing or malformed', () {
      expect(ValidationService.email(null).code, ApiCode.emailRequired);
      expect(ValidationService.email('   ').code, ApiCode.emailRequired);
      for (final bad in ['userexample.com', 'user@', 'a b@example.com', 'user@exa mple.com']) {
        expect(ValidationService.email(bad).code, ApiCode.invalidEmail, reason: bad);
      }
    });
  });

  group('password (a new password: sign-up, reset)', () {
    test('needs 8 characters with an uppercase, a lowercase letter and a digit', () {
      expect(ValidationService.password('Password1').isValid, isTrue);
      expect(ValidationService.password(null).code, ApiCode.passwordRequired);
      expect(ValidationService.password('Pass1').code, ApiCode.passwordTooShort);
      expect(ValidationService.password('password1').code, ApiCode.passwordNeedsUppercase);
      expect(ValidationService.password('PASSWORD1').code, ApiCode.passwordNeedsLowercase);
      expect(ValidationService.password('Password').code, ApiCode.passwordNeedsDigit);
    });

    test('Validators follows the same policy (one source of truth)', () {
      for (final p in ['Password1', 'Pass1', 'password1', 'PASSWORD1', 'Password']) {
        expect(Validators.isPasswordValid(p), ValidationService.password(p).isValid, reason: p);
      }
      for (final e in ['user@example.com', 'user@', 'a b@example.com']) {
        expect(Validators.isEmailValid(e), ValidationService.email(e).isValid, reason: e);
      }
    });
  });

  group('required, phone, otp', () {
    test('required reports the code the caller chose', () {
      expect(ValidationService.required('hello').isValid, isTrue);
      expect(ValidationService.required('   ').code, ApiCode.fieldRequired);
      expect(
        ValidationService.required('', code: ApiCode.passwordRequired).code,
        ApiCode.passwordRequired,
      );
    });

    test('phone', () {
      expect(ValidationService.phone('+84 912 345 678').isValid, isTrue);
      expect(ValidationService.phone('').code, ApiCode.fieldRequired);
      expect(ValidationService.phone('call me').code, ApiCode.invalidPhone);
    });

    test('otp: digits only, of the expected length', () {
      expect(ValidationService.otp('123456').isValid, isTrue);
      expect(ValidationService.otp('1234', length: 4).isValid, isTrue);
      expect(ValidationService.otp('').code, ApiCode.otpRequired);
      expect(ValidationService.otp('12345a').code, ApiCode.invalidOtp);
      expect(ValidationService.otp('12345').code, ApiCode.invalidOtp);
    });
  });

  test('1.0.0 callers still compile and get English text', () {
    // ignore: deprecated_member_use_from_same_package
    expect(ValidationService.password('Pass1').errorMessage, 'Use at least 8 characters.');
    // ignore: deprecated_member_use_from_same_package
    expect(const ValidationResult.valid().errorMessage, isNull);
    expect(
      // ignore: deprecated_member_use_from_same_package
      ValidationService.required('', fieldName: 'Name').code,
      ApiCode.fieldRequired,
    );
  });

  test('every code a rule can return has a translation in every language', () {
    final codes = <ApiCode>{
      ApiCode.emailRequired, ApiCode.invalidEmail, ApiCode.passwordRequired,
      ApiCode.passwordTooShort, ApiCode.passwordNeedsUppercase,
      ApiCode.passwordNeedsLowercase, ApiCode.passwordNeedsDigit,
      ApiCode.fieldRequired, ApiCode.invalidPhone, ApiCode.otpRequired, ApiCode.invalidOtp,
    };
    for (final locale in AppLocalizations.supportedLocales) {
      final l = lookupAppLocalizations(locale);
      for (final code in codes) {
        final text = ValidationResult.invalid(code).messageIn(l);
        expect(text, isNotNull, reason: '${code.code} in ${locale.languageCode}');
        expect(text, isNot(l.apiUnknowErrorMessage), reason: '${code.code} in ${locale.languageCode}');
      }
    }
    expect(const ValidationResult.valid().messageIn(lookupAppLocalizations(const Locale('en'))), isNull);
    expect(
      ValidationService.password('Pass1').messageIn(lookupAppLocalizations(const Locale('en'))),
      'Use at least 8 characters.',
    );
  });
}
