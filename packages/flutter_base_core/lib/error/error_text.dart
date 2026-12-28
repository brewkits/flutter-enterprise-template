import 'dart:ui' show Locale;

import 'package:core_domain/constants/enum/api_code.dart';
import 'package:core_error/error_message.dart';
import 'package:flutter_base_core/l10n/localizations.dart';

/// The text a user sees for an error: one table for the whole app.
///
/// A code the app knows always wins over the message, so a server or a
/// failure can never put developer text in front of a user. Only a code the
/// app does not know (a feature's own, like a shop's `shop.001`) shows the
/// message the server sent, and with no message at all the user gets the
/// generic "try again" line.
///
/// An app's own codes, or its own words for one of these, go in
/// `AppExtensions.errorText`. For the base, add a code here, and its line to the `.arb` files, when a new kind of
/// failure needs its own words.
String errorTextFor(ErrorMessage error, AppLocalizations l) {
  final code = error.apiCode;
  final known = code == null ? null : textForCode(code, l);
  if (known != null) return known;
  return error.message.isNotEmpty ? error.message : l.apiUnknowErrorMessage;
}

/// The app's own texts for error codes (`AppExtensions.errorText`), asked
/// before the base's.
String? Function(ApiCode code, Locale locale)? appErrorText;

/// The translated line for [code], or null when the app has none for it.
String? textForCode(ApiCode code, AppLocalizations l) {
  final own = appErrorText?.call(code, Locale(l.localeName));
  if (own != null) return own;
  if (code == ApiCode.internalError) return l.internalServerError;
  if (code == ApiCode.serviceUnavailable) return l.serviceUnavailable;
  if (code == ApiCode.unprocessableEntity) return l.unprocessableEntity;
  if (code == ApiCode.notFound) return l.notFound;
  if (code == ApiCode.forbidden) return l.forbidden;
  if (code == ApiCode.unauthorized) return l.unauthorized;
  if (code == ApiCode.badRequest) return l.badRequest;
  if (code == ApiCode.conflict) return l.conflict;
  if (code == ApiCode.tooManyRequests) return l.tooManyRequests;
  if (code == ApiCode.sessionExpired) return l.sessionExpired;
  if (code == ApiCode.jwtInvalidOrExpired) return l.sessionExpired;
  if (code == ApiCode.networkError) return l.networkError;
  if (code == ApiCode.queuedOffline) return l.savedWillSync;
  if (code == ApiCode.sslPinningFailed) return l.sslPinningFailed;
  if (code == ApiCode.integrityCheckFailed) return l.integrityCheckFailed;
  if (code == ApiCode.biometricNotSetUp) return l.biometricNotSetUp;
  if (code == ApiCode.biometricLockedOut) return l.biometricLockedOut;
  if (code == ApiCode.biometricEnrollmentChanged) return l.biometricEnrollmentChanged;
  if (code == ApiCode.biometricFailed) return l.biometricFailed;
  if (code == ApiCode.biometricUnavailable) return l.biometricUnavailable;
  if (code == ApiCode.userNotExisted) return l.userNotExisted;
  if (code == ApiCode.invalidParameters) return l.invalidParameters;
  if (code == ApiCode.emailRequired) return l.emailRequired;
  if (code == ApiCode.passwordRequired) return l.passwordRequired;
  if (code == ApiCode.invalidEmail) return l.pleaseInputValidEmail;
  if (code == ApiCode.passwordTooShort) return l.passwordTooShort;
  if (code == ApiCode.passwordNeedsUppercase) return l.passwordNeedsUppercase;
  if (code == ApiCode.passwordNeedsLowercase) return l.passwordNeedsLowercase;
  if (code == ApiCode.passwordNeedsDigit) return l.passwordNeedsDigit;
  if (code == ApiCode.fieldRequired) return l.fieldRequired;
  if (code == ApiCode.invalidPhone) return l.invalidPhone;
  if (code == ApiCode.otpRequired) return l.otpRequired;
  if (code == ApiCode.invalidOtp) return l.invalidOtp;
  if (code == ApiCode.duplicateError) return l.duplicateError;
  if (code == ApiCode.socialLoginRejected) return l.socialLoginRejected;
  if (code == ApiCode.socialAccountExists) return l.socialAccountExists;
  if (code == ApiCode.purchaseFailed) return l.purchaseFailed;
  if (code == ApiCode.storeUnavailable) return l.storeUnavailable;
  if (code == ApiCode.purchasePending) return l.purchasePending;
  if (code == ApiCode.purchaseOfAnotherAccount) return l.purchaseOfAnotherAccount;
  if (code == ApiCode.purchaseBeingConfirmed) return l.purchaseBeingConfirmed;
  if (code == ApiCode.nothingToRestore) return l.nothingToRestore;
  if (code == ApiCode.subscriptionActive) return l.subscriptionActive;
  return null;
}
