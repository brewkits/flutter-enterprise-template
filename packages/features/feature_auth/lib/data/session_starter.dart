import 'dart:async';

import 'package:core_domain/core_domain.dart';
import 'package:core_domain/services/i_app_integrity_service.dart';
import 'package:core_global_states/authentication_cubit.dart';
import 'package:feature_auth/data/repository/user_repository.dart';
import 'package:feature_auth/domain/device_registration.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:flutter_base_core/infrastructure/notification/device_repository.dart';
import 'package:injectable/injectable.dart';

@LazySingleton(as: ISessionStarter)
class SessionStarter implements ISessionStarter {
  SessionStarter(this._repository, this._authentication, this._integrity, DeviceRepository devices)
    : _device = DeviceRegistration(devices, _authentication);

  final UserRepositoryImpl _repository;
  final AuthenticationCubit _authentication;
  final IAppIntegrityService _integrity;
  final DeviceRegistration _device;

  @override
  Future<Result<User>> start(NewSession session) async {
    // As before every other sign-in.
    if (!await _integrity.performFullIntegrityCheck()) {
      return const Result.failure(ServerFailure(message: '', code: ApiCode.integrityCheckFailed));
    }
    final result = await _repository.openSession(session);
    result.when(
      success: (user) {
        _authentication.setAuthenticated(user.toCoreUser());
        unawaited(_device.register());
      },
      failure: (_) {},
    );
    return result;
  }
}
