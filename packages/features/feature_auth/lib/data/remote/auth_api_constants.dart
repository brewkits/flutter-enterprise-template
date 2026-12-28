/// API endpoints related to the Authentication feature.
class AuthApiConstants {
  AuthApiConstants._();

  static const String loginPath = '/v1/auth/login';
  static const String refreshTokenPath = '/v1/auth/token/refresh';

  /// Ends the session on the server: revokes the refresh token's family.
  static const String logoutPath = '/v1/auth/logout';

  // Biometric login (doc/architecture/biometric_login.md). `login` and
  // `revoke` carry no session, so ApiConstants.pathsToIgnoreCheckRefreshToken
  // lists them.
  static const String biometricEnrollPath = '/v1/auth/biometric/enroll';
  static const String biometricLoginPath = '/v1/auth/biometric/login';
  static const String biometricRevokePath = '/v1/auth/biometric/revoke';

  /// Sign-in with Google or Apple (doc/architecture/social_login.md). Also
  /// in ApiConstants.pathsToIgnoreCheckRefreshToken.
  static const String socialLoginPath = '/v1/auth/social/login';

  static const String getConfirmationCodeByEmail =
      '/v1/auth/login/confirmation_code?email=%s';
  static const String verifyConfirmationCode =
      '/v1/auth/login/verify_confirmation_code';
  static const String resetPassword = '/v1/auth/login/reset_password';

  /// Deletes the signed-in user's account (doc/architecture/account_deletion.md).
  static const String accountPath = '/v1/account';

  // Profile is also under auth domain since it's identity related
  static const String profilePath = '/v1/users/%d';
  static const String updateProfilePath = '/v1/users/%d';
}
