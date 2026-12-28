import 'package:core_global_states/authentication_cubit.dart';
import 'package:core_global_states/authentication_state.dart';
import 'package:flutter_base_core/infrastructure/notification/device_repository.dart';
import 'package:flutter_base_core/utils/log_util.dart';

/// Registers this phone for the signed-in user's notifications, after a
/// sign-in and without making the user wait for it.
class DeviceRegistration {
  DeviceRegistration(this._devices, this._authentication);

  final DeviceRepository _devices;
  final AuthenticationCubit _authentication;

  /// Counts the registrations started, so one left over from an earlier
  /// sign-in does not unregister the token of a newer one:
  ///   login₁ → task₁ registers → logout → login₂ → task₁ sees the logout
  ///   and unregisters → no push token after login₂.
  int _generation = 0;

  static const int _maxAttempts = 3;

  /// Returns false when the phone could not be registered.
  Future<bool> register() async {
    final generation = ++_generation;
    for (var attempt = 1; ; attempt++) {
      try {
        final token = await _devices.getStoredFCMToken();
        if (token == null || token.isEmpty) return true;

        await _devices.registerDeviceToken(token);

        // Signed out meanwhile, and no newer sign-in has taken over: stop the
        // pushes again. What remains is the moment between this check and the
        // call, at worst one stray notification.
        if (_authentication.state is! AuthenticatedState && _generation == generation) {
          Log.w('DeviceRegistration: registered after logout, unregistering');
          await _devices.unregisterDeviceToken();
        }
        return true;
      } on Exception catch (e, stack) {
        if (attempt == _maxAttempts) {
          Log.e('DeviceRegistration: failed after $_maxAttempts attempts', error: e, stackTrace: stack);
          return false;
        }
        // 1 s, then 2 s.
        final wait = Duration(seconds: 1 << (attempt - 1));
        Log.w('DeviceRegistration: attempt $attempt failed, again in ${wait.inSeconds}s');
        await Future<void>.delayed(wait);
      }
    }
  }
}
