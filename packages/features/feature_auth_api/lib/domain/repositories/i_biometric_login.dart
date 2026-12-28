import 'package:core_domain/core_domain.dart';

/// Turning biometric login on and off for the signed-in account. Signing in
/// with it is `IAuthRepository.loginWithBiometricToken`.
///
/// The server issues the token and can revoke it; the device keeps it where
/// only a biometric check can read it. See
/// doc/architecture/biometric_login.md for the backend contract.
abstract interface class IBiometricLogin {
  /// Whether the user can turn it on here: the feature flag is on and the
  /// device has usable biometrics.
  Future<bool> isOffered();

  /// Whether it is on for the signed-in account.
  Future<bool> isEnabled();

  /// Turns it on, after a biometric check. False when the user cancelled.
  /// On false or a failure nothing stays behind, here or on the server.
  Future<Result<bool>> enable({String? localizedReason});

  /// Turns it off on this device, and on the server when it can be reached;
  /// otherwise the token, no longer stored anywhere, runs out there.
  Future<Result<void>> disable();
}
