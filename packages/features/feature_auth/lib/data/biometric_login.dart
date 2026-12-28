import 'dart:async';

import 'package:core_domain/core_domain.dart';
import 'package:core_global_states/authentication_cubit.dart';
import 'package:core_global_states/authentication_state.dart';
import 'package:core_network_api/base_repository.dart';
import 'package:feature_auth/data/remote/user_remote_data_source.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:flutter_base_core/error/biometric_exception.dart';
import 'package:flutter_base_core/network/outbox_account.dart';
import 'package:flutter_base_core/services/i_biometric_service.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:injectable/injectable.dart';

@LazySingleton(as: IBiometricLogin)
class BiometricLogin extends BaseRepository implements IBiometricLogin {
  BiometricLogin(this._biometrics, this._remote, this._authentication, this._toggles);

  final IBiometricService _biometrics;
  final UserRemoteDataSource _remote;
  final AuthenticationCubit _authentication;
  final IFeatureToggleService _toggles;

  String? get _account => switch (_authentication.state) {
    AuthenticatedState(:final user) => OutboxAccount.accountForUser(user.id),
    _ => null,
  };

  @override
  Future<bool> isOffered() async =>
      _toggles.isEnabled(FeatureFlag.enableBiometricLogin) && await _biometrics.isAvailable();

  @override
  Future<bool> isEnabled() async {
    final account = _account;
    return account != null && (await _biometrics.enrollment())?.accountId == account;
  }

  @override
  Future<Result<bool>> enable({String? localizedReason}) async {
    BiometricException? refused;
    final result = await executeApi(() async {
      final account = _account;
      if (account == null) throw StateError('Biometric login needs a signed-in user');
      final previous = await _biometrics.enrollment();
      final grant = await _remote.enrollBiometric();
      try {
        await _biometrics.saveToken(
          grant.token,
          enrollment: BiometricEnrollment(id: grant.enrollmentId, accountId: account),
          localizedReason: localizedReason,
        );
      } on Object catch (e) {
        await _biometrics.clearToken();
        unawaited(revokeOnServer(_remote, grant.enrollmentId));
        if (e is! BiometricException) rethrow;
        refused = e;
        return false;
      } finally {
        // Replaced or cleared above, in every case.
        if (previous != null) unawaited(revokeOnServer(_remote, previous.id));
      }
      return true;
    });
    return switch (refused) {
      null || BiometricCancelledException() => result,
      final e => Result.failure(BusinessFailure(message: '', code: e.code, originalError: e)),
    };
  }

  @override
  Future<Result<void>> disable() => executeApi(() async {
    final enrollment = await _biometrics.enrollment();
    await _biometrics.clearToken();
    if (enrollment != null) unawaited(revokeOnServer(_remote, enrollment.id));
  });

  /// Best effort, like the server side of a logout: the device has already
  /// forgotten the token.
  static Future<void> revokeOnServer(UserRemoteDataSource remote, String enrollmentId) async {
    try {
      await remote.revokeBiometric(enrollmentId).timeout(const Duration(seconds: 10));
    } on Object catch (e) {
      Log.w('BiometricLogin: could not revoke on the server: $e');
    }
  }
}
