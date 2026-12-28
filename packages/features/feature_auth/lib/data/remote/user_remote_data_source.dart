import 'package:feature_auth/data/models/biometric_grant.dart';
import 'package:feature_auth/data/models/login_request.dart';
import 'package:feature_auth/data/models/login_response.dart';
import 'package:feature_auth/data/models/reset_password_request.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:feature_auth/data/models/verify_confirmation_code_request.dart';
import 'package:feature_auth/data/remote/auth_api_constants.dart';
import 'package:core_network_api/base_remote_data_source.dart';
import 'package:core_network_api/request_signing.dart';
import 'package:dio/dio.dart' show Options;
import 'package:injectable/injectable.dart';

@lazySingleton
class UserRemoteDataSource extends BaseRemoteDataSource {
  UserRemoteDataSource(super.restClient);

  Future<LoginResponse> login(LoginRequest request) async {
    final result = await post(
      AuthApiConstants.loginPath,
      data: request.toJson(),
    );
    return LoginResponse.fromJson(result.data as Map<String, dynamic>);
  }

  /// Revokes [refreshToken]'s session on the server, so a copy of it (or of
  /// its access token) stops working. Signed with the app key: the session
  /// key is already gone when this runs.
  Future<void> logout(String refreshToken) async {
    await post(
      AuthApiConstants.logoutPath,
      data: {'refresh_token': refreshToken},
      options: Options(extra: const {kSignWithAppKeyExtra: true}),
    );
  }

  /// Turns biometric login on for this device. The token is only ever in
  /// this answer.
  Future<BiometricGrant> enrollBiometric() async {
    final result = await post(AuthApiConstants.biometricEnrollPath);
    return BiometricGrant.fromJson(result.data as Map<String, dynamic>);
  }

  Future<LoginResponse> loginWithBiometricToken(String token) async {
    final result = await post(
      AuthApiConstants.biometricLoginPath,
      data: {'biometric_token': token},
    );
    return LoginResponse.fromJson(result.data as Map<String, dynamic>);
  }

  Future<LoginResponse> loginWithSocialCredential(SocialCredential credential) async {
    final result = await post(
      AuthApiConstants.socialLoginPath,
      data: {
        'provider': credential.provider,
        'id_token': credential.idToken,
        'nonce': credential.nonce,
        'authorization_code': ?credential.authorizationCode,
        'full_name': ?credential.fullName,
      },
    );
    return LoginResponse.fromJson(result.data as Map<String, dynamic>);
  }

  /// Turns [enrollmentId] off on the server. Signed with the app key: it
  /// also runs after the session ended.
  Future<void> revokeBiometric(String enrollmentId) async {
    await post(
      AuthApiConstants.biometricRevokePath,
      data: {'enrollment_id': enrollmentId},
      options: Options(extra: const {kSignWithAppKeyExtra: true}),
    );
  }

  Future<User> getProfile(int id) async {
    final result = await get(
      AuthApiConstants.profilePath.replaceFirst('%d', '$id'),
    );
    return User.fromJson(result.data as Map<String, dynamic>);
  }

  Future<void> getConfirmationCodeByEmail(String email) async {
    await get(
      AuthApiConstants.getConfirmationCodeByEmail.replaceFirst(
        '%s',
        Uri.encodeComponent(email),
      ),
    );
  }

  Future<void> verifyConfirmationCode(
    String email,
    String confirmationCode,
  ) async {
    final request = VerifyConfirmationCodeRequest(
      email: email,
      confirmationCode: confirmationCode,
    );
    await post(AuthApiConstants.verifyConfirmationCode, data: request.toJson());
  }

  Future<void> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    final request = ResetPasswordRequest(
      confirmationCode: otp,
      email: email,
      newPassword: newPassword,
    );
    await patch(
      AuthApiConstants.resetPassword,
      data: request.toJson(),
    );
  }

  /// Asks the server to delete the signed-in user's account.
  Future<void> deleteAccount() async {
    await delete(AuthApiConstants.accountPath);
  }

  Future<User> updateProfile(int userId, Map<String, dynamic> fields) async {
    final result = await put(
      AuthApiConstants.updateProfilePath.replaceFirst('%d', '$userId'),
      data: fields,
    );
    return User.fromJson(result.data as Map<String, dynamic>);
  }
}
