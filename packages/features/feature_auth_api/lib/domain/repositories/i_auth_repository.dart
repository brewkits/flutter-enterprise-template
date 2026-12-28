import 'package:feature_auth_api/src/models/user.dart';
import 'package:feature_auth_api/domain/repositories/i_user_repository.dart'
    show IUserRepository;

import 'package:core_domain/core_domain.dart';

/// Authentication-specific repository contract.
///
/// Follows Interface Segregation Principle: classes that only need to
/// authenticate users should not depend on profile-update methods, and
/// vice-versa. See also [IUserRepository] for profile operations.
///
/// The concrete implementation lives in the data layer
/// (`feature_auth/data/repository/user_repository.dart`).
abstract class IAuthRepository {
  /// Authenticates with [email]/[password] and returns the authed profile.
  Future<Result<User>> loginAndGetProfile({
    required String email,
    required String password,
  });

  /// Signs in with the [token] `IBiometricLogin.enable` stored, and returns
  /// the authed profile. When the server refuses the token (revoked or
  /// expired) it is removed from the device, and the failure asks for the
  /// password (`ApiCode.biometricNotSetUp`).
  Future<Result<User>> loginWithBiometricToken(String token);

  /// Signs out the current user, clears tokens, and unregisters FCM.
  Future<Result<void>> logout();

  /// Deletes the signed-in user's account on the server, then removes every
  /// trace of it from this device (tokens, profile, local database, stored
  /// biometric login). Needed by the App Store (guideline 5.1.1(v)) and
  /// Google Play for any app that lets users create an account. On failure
  /// nothing local is removed, so the user can try again. See
  /// doc/architecture/account_deletion.md for the backend contract.
  Future<Result<void>> deleteAccount();

  /// Sends a one-time passcode to [email] for the forgot-password flow.
  Future<Result<void>> sendConfirmationCode(String email);

  /// Verifies that [otpCode] is valid for [email].
  Future<Result<void>> verifyOtp({required String email, required String otpCode});

  /// Resets the password using a verified [otp].
  Future<Result<void>> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  });
}
