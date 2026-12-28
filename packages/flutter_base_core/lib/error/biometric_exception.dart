import 'package:core_domain/constants/enum/api_code.dart';

class BiometricException implements Exception {
  const BiometricException(this.message);

  /// For logs. Show [code] to the user instead (translated with
  /// `textForCode`): this text is English and not meant for the screen.
  final String message;

  /// What happened, as a code with a translation in every language.
  ApiCode get code => ApiCode.biometricFailed;

  @override
  String toString() => message;
}

/// The user closed the prompt. Not an error to show.
class BiometricCancelledException extends BiometricException {
  const BiometricCancelledException([super.message = 'The biometric prompt was cancelled.']);
}

/// The device cannot check biometrics well enough (no strong sensor, none
/// enrolled, no screen lock).
class BiometricUnavailableException extends BiometricException {
  const BiometricUnavailableException(super.message);

  @override
  ApiCode get code => ApiCode.biometricUnavailable;
}

class BiometricLockedOutException extends BiometricException {
  const BiometricLockedOutException(super.message);

  @override
  ApiCode get code => ApiCode.biometricLockedOut;
}

class BiometricEnrollmentChangedException extends BiometricException {
  const BiometricEnrollmentChangedException(super.message);

  @override
  ApiCode get code => ApiCode.biometricEnrollmentChanged;
}
