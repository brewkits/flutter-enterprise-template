import 'package:core_domain/core_domain.dart';
import 'package:feature_auth_api/domain/repositories/i_auth_repository.dart';
import 'package:flutter_base_core/infrastructure/notification/device_repository.dart';
import 'package:flutter_base_core/utils/log_util.dart';

/// Deletes the user's account.
///
/// The push token is unregistered first, best-effort, while the session can
/// still sign the request; then [IAuthRepository.deleteAccount] deletes the
/// account and the local data.
class DeleteAccountUseCase {
  const DeleteAccountUseCase(this._repository, this._deviceRepository);

  final IAuthRepository _repository;
  final DeviceRepository _deviceRepository;

  Future<Result<void>> call() async {
    try {
      await _deviceRepository.unregisterDeviceToken();
    } on Exception catch (e, stack) {
      Log.w('DeleteAccountUseCase: could not unregister the push token; deleting anyway', error: e, stackTrace: stack);
    }
    return _repository.deleteAccount();
  }
}
