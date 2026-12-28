import 'package:core_domain/core_domain.dart';
import 'package:feature_auth_api/domain/repositories/i_auth_repository.dart';
import 'package:flutter_base_core/infrastructure/notification/device_repository.dart';
import 'package:flutter_base_core/utils/log_util.dart';

/// Encapsulates the logout business logic.
///
/// Logout involves two steps in this order:
///   1. **Unregister FCM device token** from the backend (best-effort).
///   2. **Clear local auth data** via [IAuthRepository.logout].
///
/// Device-token cleanup is owned here rather than in [IAuthRepository] to
/// follow the Dependency Inversion Principle: the data-layer repository
/// should not depend on infrastructure concerns (push notifications).
/// [LogoutUseCase] is the coordinator that knows which infrastructure must
/// be cleaned up on logout.
class LogoutUseCase {
  const LogoutUseCase(this._repository, this._deviceRepository);

  final IAuthRepository _repository;
  final DeviceRepository _deviceRepository;

  Future<Result<void>> call() async {
    // Step 1: Best-effort — a network failure here must NOT block local cleanup.
    try {
      await _deviceRepository.unregisterDeviceToken();
    } on Exception catch (e, stack) {
      Log.e(
        'LogoutUseCase: Failed to unregister device token — proceeding with local logout',
        error: e,
        stackTrace: stack,
      );
    }

    // Step 2: Clear tokens and user data from local storage.
    return _repository.logout();
  }
}
