import 'package:core_domain/constants/enum/api_code.dart';
import 'dart:ui' show Locale;

import 'package:email_validator/email_validator.dart';
import 'package:flutter_base_core/error/error_text.dart';
import 'package:flutter_base_core/l10n/localizations.dart';

/// Centralised business-rule validation: the one place a rule is written.
///
/// A rule answers with an [ApiCode], never with text, so the same check
/// serves both layers:
///
/// ```dart
/// // A form field shows it in the user's language:
/// InputTextField(
///   validator: (v) => ValidationService.email(v).messageIn(language),
/// )
///
/// // A use case returns it as a coded failure:
/// final check = ValidationService.email(email);
/// if (!check.isValid) {
///   return Result.failure(BusinessFailure(message: '', code: check.code));
/// }
/// ```
///
/// The page then shows the failure like any other coded error
/// (`errorTextFor`), translated.
abstract final class ValidationService {
  // ─── Email ────────────────────────────────────────────────────────────────

  /// A present, well-formed address (surrounding spaces ignored, as a
  /// keyboard or autofill may add them).
  static ValidationResult email(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return const ValidationResult.invalid(ApiCode.emailRequired);
    if (!EmailValidator.validate(email)) {
      return const ValidationResult.invalid(ApiCode.invalidEmail);
    }
    return const ValidationResult.valid();
  }

  // ─── Password ─────────────────────────────────────────────────────────────

  /// Minimum length of a new password.
  static const passwordMinLength = 8;

  /// The policy for a **new** password (sign-up, reset): at least
  /// [passwordMinLength] characters with an uppercase letter, a lowercase
  /// letter and a digit. Signing in only needs a password to be present
  /// (`required(..., code: ApiCode.passwordRequired)`): a stricter check
  /// there would lock out accounts made under an older policy.
  static ValidationResult password(String? value) {
    if (value == null || value.isEmpty) {
      return const ValidationResult.invalid(ApiCode.passwordRequired);
    }
    if (value.length < passwordMinLength) {
      return const ValidationResult.invalid(ApiCode.passwordTooShort);
    }
    if (!RegExp('[A-Z]').hasMatch(value)) {
      return const ValidationResult.invalid(ApiCode.passwordNeedsUppercase);
    }
    if (!RegExp('[a-z]').hasMatch(value)) {
      return const ValidationResult.invalid(ApiCode.passwordNeedsLowercase);
    }
    if (!RegExp(r'\d').hasMatch(value)) {
      return const ValidationResult.invalid(ApiCode.passwordNeedsDigit);
    }
    return const ValidationResult.valid();
  }

  // ─── Required field ───────────────────────────────────────────────────────

  /// Present and not only spaces. [code] names what is missing.
  static ValidationResult required(
    String? value, {
    ApiCode code = ApiCode.fieldRequired,
    @Deprecated('Pass the code that names the field instead; ignored.')
    String? fieldName,
  }) {
    if (value == null || value.trim().isEmpty) return ValidationResult.invalid(code);
    return const ValidationResult.valid();
  }

  // ─── Phone ────────────────────────────────────────────────────────────────

  static ValidationResult phone(String? value) {
    if (value == null || value.trim().isEmpty) {
      return const ValidationResult.invalid(ApiCode.fieldRequired);
    }
    final phoneRegex = RegExp(r'^\+?[\d\s\-()]{7,15}$');
    if (!phoneRegex.hasMatch(value.trim())) {
      return const ValidationResult.invalid(ApiCode.invalidPhone);
    }
    return const ValidationResult.valid();
  }

  // ─── OTP ──────────────────────────────────────────────────────────────────

  static ValidationResult otp(String? value, {int length = 6}) {
    if (value == null || value.isEmpty) {
      return const ValidationResult.invalid(ApiCode.otpRequired);
    }
    if (value.length != length || !RegExp(r'^\d+$').hasMatch(value)) {
      return const ValidationResult.invalid(ApiCode.invalidOtp);
    }
    return const ValidationResult.valid();
  }
}

/// The answer of a [ValidationService] rule.
class ValidationResult {
  const ValidationResult.valid() : code = null;

  const ValidationResult.invalid(ApiCode this.code);

  /// What is wrong; null when valid. Translate it with [messageIn].
  final ApiCode? code;

  bool get isValid => code == null;

  /// The English text, as 1.0.0 returned it. Show [messageIn] instead: it is
  /// in the user's language.
  @Deprecated('Use code, and messageIn(AppLocalizations) to show it.')
  String? get errorMessage =>
      code == null ? null : messageIn(lookupAppLocalizations(const Locale('en')));

  /// The text to show in [l]'s language, or null when valid: exactly what
  /// a `FormField.validator` returns.
  String? messageIn(AppLocalizations l) {
    final code = this.code;
    if (code == null) return null;
    return textForCode(code, l) ?? l.invalidParameters;
  }
}
