import 'dart:async';

import 'package:core_bloc_base/presentation/app_failure_ext.dart';
import 'package:core_bloc_base/presentation/base_cubit.dart';
import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:core_bloc_base/presentation/bloc_relay.dart';
import 'package:core_domain/constants/enum/api_code.dart';
import 'package:core_error/error_message.dart';
import 'package:core_domain/constants/enum/toast_type.dart';
import 'package:core_domain/domain/feature_flag.dart';
import 'package:core_domain/services/i_app_integrity_service.dart';
import 'package:core_domain/services/i_feature_toggle_service.dart';
import 'package:core_global_states/authentication_cubit.dart';
import 'package:feature_auth/domain/device_registration.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_core/error/biometric_exception.dart';
import 'package:flutter_base_core/infrastructure/notification/device_repository.dart';
import 'package:flutter_base_core/services/i_biometric_service.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:injectable/injectable.dart';

@injectable
class LoginCubit extends BaseCubit<User> {
  LoginCubit(
    this._authRepository,
    this._authenticationCubit,
    DeviceRepository deviceRepository,
    this._biometricService,
    this._featureToggleService,
    this._appIntegrityService, {
    ISocialLogin? socialLogin,
  }) : _socialLogin = socialLogin,
       _device = DeviceRegistration(deviceRepository, _authenticationCubit);

  final IAuthRepository _authRepository;
  final AuthenticationCubit _authenticationCubit;
  final DeviceRegistration _device;
  final IBiometricService _biometricService;
  final IFeatureToggleService _featureToggleService;
  final IAppIntegrityService _appIntegrityService;
  final ISocialLogin? _socialLogin;
  bool _askingProvider = false;

  /// The Google, Apple... buttons to show.
  Future<List<SocialSignIn>> get socialProviders async => await _socialLogin?.available() ?? const [];

  bool get isBiometricLoginEnabled =>
      _featureToggleService.isEnabled(FeatureFlag.enableBiometricLogin);

  Future<bool> get isBiometricSupported => _biometricService.isAvailable();

  Future<bool> get hasBiometricToken => _biometricService.hasToken();

  /// Dispatches a toast whose text is resolved by the page from [code]
  /// (see `BasePageState.resolveLocalizedMessage`), so the cubit never
  /// carries user-facing, non-localized strings.
  void _showCodedToast(ApiCode code, ToastType type) {
    dispatchEffect(
      ShowToastEffect(
        message: '',
        type: type,
        errorData: ErrorMessage(message: '', apiCode: code),
      ),
    );
  }

  Future<void> login(String email, String password) async {
    final isSafe = await _appIntegrityService.performFullIntegrityCheck();
    if (!isSafe) {
      _showCodedToast(ApiCode.integrityCheckFailed, ToastType.error);
      return;
    }

    await requestResult(
      // Through the use case, as the architecture intends: it trims the
      // email (keyboards and autofill add a trailing space, which used to
      // reach the server and fail the login) and checks required fields.
      // The password is passed as typed.
      request: () => LoginUseCase(_authRepository)(
        email: email,
        password: password,
      ),
      onSuccess: (user) {
        emit(DataState.success(user));
        // Update global auth state to trigger application-wide navigation (e.g., to Home).
        _authenticationCubit.setAuthenticated(user.toCoreUser());

        // Token registration is handled out-of-band to ensure login responsiveness.
        unawaited(_registerDevice());
      },
    );
  }

  /// [localizedReason] is the OS biometric-prompt text. The page passes the
  /// localized string; without it the current locale's default is used.
  Future<void> biometricLogin({String? localizedReason}) async {
    final isSafe = await _appIntegrityService.performFullIntegrityCheck();
    if (!isSafe) {
      _showCodedToast(ApiCode.integrityCheckFailed, ToastType.error);
      return;
    }

    try {
      // The prompt is the system's own, shown because only a biometric check
      // can read the token.
      final token = await _biometricService.loadToken(
        localizedReason: localizedReason ?? language.biometricAuthReason,
      );
      if (token == null) {
        _showCodedToast(ApiCode.biometricNotSetUp, ToastType.warning);
        return;
      }
      await requestResult(
        request: () => _authRepository.loginWithBiometricToken(token),
        onSuccess: (user) {
          emit(DataState.success(user));
          _authenticationCubit.setAuthenticated(user.toCoreUser());
          unawaited(_registerDevice());
        },
      );
    } on BiometricCancelledException {
      // The user's choice; the password form is still there.
    } on BiometricException catch (e) {
      // The code, translated: e.message is English, for logs.
      Log.w('LoginCubit: biometric login failed: ${e.message}');
      _showCodedToast(e.code, ToastType.error);
    }
  }

  /// Signs in with the account the user has at [provider]. Closing the
  /// provider's screen changes nothing here.
  Future<void> socialLogin(SocialSignIn provider) async {
    final social = _socialLogin;
    if (social == null || _askingProvider) return;
    _askingProvider = true;
    final SocialCredential? credential;
    try {
      if (!await _appIntegrityService.performFullIntegrityCheck()) {
        _showCodedToast(ApiCode.integrityCheckFailed, ToastType.error);
        return;
      }
      credential = await provider.authenticate();
    } on Object catch (e, s) {
      Log.e('LoginCubit: ${provider.id} sign-in failed', error: e, stackTrace: s);
      _showCodedToast(ApiCode.socialLoginRejected, ToastType.error);
      return;
    } finally {
      _askingProvider = false;
    }
    // The page may have gone while the provider's screen was open.
    if (credential == null || isClosed) return;
    final answer = credential;
    await requestResult(
      request: () => social.signIn(answer),
      onSuccess: (user) {
        emit(DataState.success(user));
        _authenticationCubit.setAuthenticated(user.toCoreUser());
        unawaited(_registerDevice());
      },
      onFailure: (failure) {
        // Otherwise the provider would offer the refused account again.
        unawaited(provider.signOut().onError((e, _) => Log.w('LoginCubit: ${provider.id} sign-out failed: $e')));
        emit(DataState.error(failure.toErrorMessage()));
      },
    );
  }

  /// Goes on after this cubit closed: the login page is replaced right after
  /// a successful login. Only the toast needs the page.
  Future<void> _registerDevice() async {
    if (!await _device.register() && !isClosed) {
      showToast(message: language.pushNotificationsUnavailable);
    }
  }
}
