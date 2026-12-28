import 'package:meta/meta.dart';

@immutable
class ApiCode {
  /// A code of an app's own backend: `static const soldOut = ApiCode('shop.001')`.
  /// Its text comes from `AppExtensions.errorText`, or is the message the
  /// server sent.
  const ApiCode(String this.code);

  const ApiCode._(this.code);
  final String? code;

  // ========== Authentication codes ==========
  static const userNotExisted = ApiCode._('auth.001');
  static const sessionExpired = ApiCode._('auth.005');
  static const invalidConfirmationCode = ApiCode._('auth.006');

  /// Google or Apple sign-in failed, or the server could not confirm it.
  static const socialLoginRejected = ApiCode._('auth.008');

  /// The email already has an account that must be opened with its password.
  static const socialAccountExists = ApiCode._('auth.009');
  static const jwtInvalidOrExpired = ApiCode._('auth.401');
  static const tooManyRequests = ApiCode._('auth.429');

  // ========== Client-side security / biometric codes ==========
  // Raised locally (never returned by the server) so the UI layer can map
  // them to localized strings via BasePageState.resolveLocalizedMessage.
  static const integrityCheckFailed = ApiCode._('secu.001');

  static const biometricNotSetUp = ApiCode._('bio.001');
  static const biometricLockedOut = ApiCode._('bio.002');
  static const biometricEnrollmentChanged = ApiCode._('bio.003');
  static const biometricFailed = ApiCode._('bio.004');
  static const biometricUnavailable = ApiCode._('bio.005');

  // ========== Parameter error codes (shared across multiple APIs) ==========
  static const invalidParameters = ApiCode._('para.001');

  // ========== Client-side validation codes ==========
  static const emailRequired = ApiCode._('vali.001');
  static const passwordRequired = ApiCode._('vali.002');
  static const invalidEmail = ApiCode._('vali.003');
  static const passwordTooShort = ApiCode._('vali.004');
  static const passwordNeedsUppercase = ApiCode._('vali.005');
  static const passwordNeedsLowercase = ApiCode._('vali.006');
  static const passwordNeedsDigit = ApiCode._('vali.007');
  static const fieldRequired = ApiCode._('vali.008');
  static const invalidPhone = ApiCode._('vali.009');
  static const otpRequired = ApiCode._('vali.010');
  static const invalidOtp = ApiCode._('vali.011');

  // ========== System codes ==========
  static const badRequest = ApiCode._('syst.400');
  static const unauthorized = ApiCode._('syst.401');
  static const forbidden = ApiCode._('syst.403');
  static const notFound = ApiCode._('syst.404');
  static const conflict = ApiCode._('syst.409');
  static const unprocessableEntity = ApiCode._('syst.422');
  static const internalError = ApiCode._('syst.500');
  static const serviceUnavailable = ApiCode._('syst.503');

  // ========== Network codes ==========
  static const networkError = ApiCode._('netw.000');

  /// A write stored in the outbox; it will be sent later. Not an error for
  /// the user ("saved, will sync").
  static const queuedOffline = ApiCode._('netw.queued');

  /// The caller cancelled the request (`CancelToken`). Usually not shown.
  static const requestCancelled = ApiCode._('netw.cancel');

  /// The server's certificate did not match the pinned one.
  static const sslPinningFailed = ApiCode._('secu.002');

  // ========== Purchases ==========
  /// The store or the server refused the purchase.
  static const purchaseFailed = ApiCode._('purc.001');

  /// The store cannot be reached, or sells nothing here (raised locally).
  static const storeUnavailable = ApiCode._('purc.002');

  /// Waiting for the payment: cash at a shop, a parent's approval.
  static const purchasePending = ApiCode._('purc.003');
  static const purchaseOfAnotherAccount = ApiCode._('purc.004');

  /// Paid, but the server has not confirmed it yet (raised locally).
  static const purchaseBeingConfirmed = ApiCode._('purc.005');
  static const nothingToRestore = ApiCode._('purc.006');
  static const subscriptionActive = ApiCode._('purc.007');

  // ========== Resource codes ==========
  static const duplicateError = ApiCode._('reso.001');

  static const List<ApiCode> _knownValues = [
    invalidConfirmationCode,
    tooManyRequests,
    userNotExisted,
    sessionExpired,
    jwtInvalidOrExpired,
    integrityCheckFailed,
    biometricNotSetUp,
    biometricLockedOut,
    biometricEnrollmentChanged,
    biometricFailed,
    biometricUnavailable,
    invalidParameters,
    emailRequired,
    passwordRequired,
    invalidEmail,
    passwordTooShort,
    passwordNeedsUppercase,
    passwordNeedsLowercase,
    passwordNeedsDigit,
    fieldRequired,
    invalidPhone,
    otpRequired,
    invalidOtp,
    badRequest,
    unauthorized,
    forbidden,
    notFound,
    conflict,
    unprocessableEntity,
    internalError,
    serviceUnavailable,
    networkError,
    queuedOffline,
    requestCancelled,
    sslPinningFailed,
    duplicateError,
    socialLoginRejected,
    socialAccountExists,
    purchaseFailed,
    storeUnavailable,
    purchasePending,
    purchaseOfAnotherAccount,
    purchaseBeingConfirmed,
    nothingToRestore,
    subscriptionActive,
  ];

  /// The code for an HTTP status when the server sent none of its own, so
  /// every failure reaches the UI with a code it can translate instead of
  /// raw text. Null for statuses that are not errors.
  static ApiCode? forHttpStatus(int? status) {
    if (status == null || status < 400) return null;
    return switch (status) {
      400 => badRequest,
      401 => unauthorized,
      403 => forbidden,
      404 => notFound,
      409 => conflict,
      422 => unprocessableEntity,
      429 => tooManyRequests,
      502 || 503 || 504 => serviceUnavailable,
      >= 500 => internalError,
      _ => badRequest,
    };
  }

  static ApiCode? fromValue(String? value) {
    if (value == null) {
      return null;
    }
    for (final known in _knownValues) {
      if (known.code == value) {
        return known;
      }
    }
    return ApiCode._(value);
  }

  bool get isUnknown => !_knownValues.contains(this);

  @override
  bool operator ==(Object other) => other is ApiCode && code == other.code;

  @override
  int get hashCode => code.hashCode;
}
