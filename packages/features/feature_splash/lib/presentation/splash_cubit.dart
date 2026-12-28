import 'dart:async';
import 'dart:convert';

import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:core_bloc_base/presentation/base_cubit.dart';
import 'package:flutter/foundation.dart';
import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:core_domain/domain/core_user.dart';
import 'package:core_domain/services/i_feature_toggle_service.dart';
import 'package:core_global_states/authentication_cubit.dart';
import 'package:core_global_states/common_repository.dart';
import 'package:core_network_api/i_rest_client.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_core/app/min_version_checker.dart';
import 'package:flutter_base_core/error/biometric_exception.dart';
import 'package:flutter_base_core/network/pin_updater_service.dart';
import 'package:flutter_base_core/services/i_biometric_service.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:injectable/injectable.dart';

@injectable
class SplashCubit extends BaseCubit<CoreUser?> {
  SplashCubit(
    this._userRepository,
    this._authenticationCubit,
    this._commonRepository,
    this._featureToggleService,
    this._biometricService,
    this._pinUpdater,
    this._restClient,
    this._minVersionChecker,
  ) : super() {
    Log.d('SplashCubit: constructor called');
  }

  final IUserRepository _userRepository;
  final AuthenticationCubit _authenticationCubit;
  final CommonRepository _commonRepository;
  final IFeatureToggleService _featureToggleService;
  final IBiometricService _biometricService;
  final PinUpdaterService _pinUpdater;
  final IRestClient _restClient;
  final MinVersionChecker _minVersionChecker;

  /// Initiates the full splash sequence sequentially.
  /// First loads app config/feature toggles, then checks authentication.
  Future<void> initSplash() async {
    Log.d('SplashCubit: initiating splash sequence...');
    await getAppSetting();
    await checkAuthentication();
  }

  /// Loads app config via Cache-First strategy.
  ///
  /// [CommonRepository.getAppSetting] returns immediately after reading the
  /// local cache and launches a background sync — no timeout guard needed here.
  @visibleForTesting
  Future<void> getAppSetting() async {
    try {
      Log.d('SplashCubit: fetching app settings...');
      // Both calls run concurrently — app config and feature flags are
      // independent; no ordering requirement between them.
      await Future.wait([
        _commonRepository.getAppSetting(),
        _featureToggleService.fetchAndActivate(),
      ]);
      Log.d('SplashCubit: app settings and feature flags applied.');

      // Must run after fetchAndActivate() so the remote min-version value is fresh.
      _minVersionChecker.check();

      // Rotate dynamic SSL Pinning keys using Remote Config or CDN
      await _updateSslPinning();
    } on Object catch (e, stack) {
      Log.e('Failed to get app setting', error: e, stackTrace: stack);
    }
  }

  Future<void> _updateSslPinning() async {
    try {
      // 1. Check if there is an OTA payload directly in Remote Config JSON config.
      final otaPayloadMap = _featureToggleService.getJsonConfig('ssl_pinning_ota_payload');
      if (otaPayloadMap.isNotEmpty) {
        Log.d('SplashCubit: Found dynamic SSL fingerprints payload in Remote Config.');
        final payloadJson = jsonEncode(otaPayloadMap);
        final success = await _pinUpdater.verifyAndApplyOtaPayload(payloadJson);
        if (success) {
          Log.d('SplashCubit: Dynamic SSL fingerprints updated successfully from Remote Config.');
          return;
        }
      }

      // 2. Fallback to CDN URL if provided
      final cdnUrl = _featureToggleService.getString('ssl_pinning_cdn_url');
      if (cdnUrl.isNotEmpty) {
        Log.d('SplashCubit: Fetching dynamic SSL fingerprints from CDN: $cdnUrl');
        // PinUpdater fetches and verifies the signed pin file itself, from a
        // CDN that does not use the API envelope.
        // ignore: no_direct_dio_in_feature
        final customDio = _restClient.getDio(customUrl: cdnUrl);
        await _pinUpdater.refreshPins(customDio, cdnUrl);
      }
    } on Object catch (e, stack) {
      Log.e('SplashCubit: Failed to update dynamic SSL Pinning', error: e, stackTrace: stack);
    }
  }

  @visibleForTesting
  Future<void> checkAuthentication() async {
    Log.d('SplashCubit: checking authentication...');

    // 1. Check if there is an active local session first. If not, skip biometrics entirely.
    final localUserResult = await _userRepository.getLocalUser();
    final localUser = localUserResult.when(success: (u) => u, failure: (_) => null);
    if (localUser == null) {
      Log.d('SplashCubit: no local session, skipping biometric check.');
      _finishLoggedOut();
      return;
    }

    // 2. Biometric protection: if user enabled biometrics, prompt to unlock the session.
    try {
      if (await _biometricService.hasToken()) {
        // The user locked the session behind biometrics. A device that can
        // no longer check them (enrollment removed, sensor unavailable) must
        // not open the session without a check: sign in with the password,
        // as authenticate() asks when the enrollment changed.
        if (!await _biometricService.isAvailable()) {
          Log.w('SplashCubit: biometric lock is on but biometrics are unavailable; password login required.');
          _finishLoggedOut();
          return;
        }
        Log.d('SplashCubit: prompting biometric authentication...');
        // Reading the token, not just authenticate(): that accepts any
        // fingerprint on the device, also one added since the user turned
        // this on. The token is lost when one is added.
        final token = await _biometricService.loadToken(
          localizedReason: language.biometricAuthReason,
        );
        if (token == null) {
          _finishLoggedOut();
          return;
        }
      }
    } on BiometricCancelledException {
      Log.d('SplashCubit: biometric check cancelled.');
      _finishLoggedOut();
      return;
    } on Object catch (e) {
      Log.e('SplashCubit: biometric check failed, blocking auto-login', error: e);
      _finishLoggedOut();
      return;
    }

    // 3. Enter the app with the stored session right away.
    //
    // The profile refresh used to gate this step behind a 5 s timeout, so a
    // slow or flaky network sent a logged-in user to the login screen. A
    // stored session is enough to enter; if the server has revoked it, the
    // token refresh fails and SessionRepository logs the user out.
    final coreUser = localUser.toCoreUser();
    _authenticationCubit.setAuthenticated(coreUser);
    emit(DataState.success(coreUser));

    // 4. Refresh the stored profile in the background. This does not emit a
    // new AuthenticatedState: the app listener navigates on every
    // authenticated emission, which would pull the user back to home.
    unawaited(_refreshProfileInBackground());
  }

  Future<void> _refreshProfileInBackground() async {
    try {
      final result = await _userRepository.getCurrentUser();
      result.when(
        success: (_) => Log.d('SplashCubit: profile refreshed in background.'),
        failure: (e) => Log.w('SplashCubit: background profile refresh failed: $e'),
      );
    } on Object catch (e, stack) {
      Log.e('SplashCubit: background profile refresh threw', error: e, stackTrace: stack);
    }
  }

  /// No usable session: tell the app the startup check is done (so the router
  /// sends protected locations to login) and let the splash page navigate.
  void _finishLoggedOut() {
    _authenticationCubit.setUnauthenticated();
    emit(const DataState.empty());
  }
}
