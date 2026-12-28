import 'package:feature_settings/presentation/cubit/settings_state.dart';
import 'package:core_bloc_base/presentation/app_failure_ext.dart';
import 'package:core_bloc_base/presentation/base_cubit.dart';
import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:core_bloc_base/presentation/bloc_relay.dart' show ShowToastEffect;
import 'package:core_domain/constants/enum/toast_type.dart';
import 'package:core_global_states/authentication_cubit.dart';
import 'package:core_global_states/authentication_state.dart';
import 'package:core_global_states/consent_cubit.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:injectable/injectable.dart';

@injectable
class SettingsCubit extends BaseCubit<SettingsData> {
  SettingsCubit(
    this.consent,
    this._authentication,
    this._deleteAccount,
    this._logout,
    this._biometricLogin, {
    IStoreSubscription? storeSubscription,
  }) : _storeSubscription = storeSubscription,
       super.withInitialData(const SettingsData());

  /// The user's analytics and crash-report choices, for the Privacy section.
  final ConsentCubit consent;
  final AuthenticationCubit _authentication;
  final DeleteAccountUseCase _deleteAccount;
  final LogoutUseCase _logout;
  final IBiometricLogin _biometricLogin;

  final IStoreSubscription? _storeSubscription;

  /// Whether deleting the account would leave the user paying a store.
  bool get keepsPayingAfterDeletion => _storeSubscription?.willBeChargedAgain ?? false;

  /// Whether the Account section (with account deletion) is shown.
  bool get isSignedIn => _authentication.state is AuthenticatedState;

  /// Records the user's choice for [purpose].
  Future<void> setConsent(ConsentPurpose purpose, {required bool granted}) =>
      consent.choose({purpose: granted});

  /// Finds out whether to show the biometric login switch, and its state. One
  /// that is on stays visible even when it is no longer offered, so the user
  /// can always turn it off.
  Future<void> loadBiometricLogin() async {
    if (!isSignedIn) return;
    final on = await _biometricLogin.isEnabled();
    final offered = on || await _biometricLogin.isOffered();
    if (isClosed) return;
    emit(DataState.success(_currentData.copyWith(showBiometricLogin: offered, isBiometricLoginOn: on)));
  }

  /// [localizedReason] is the text of the system's biometric prompt.
  Future<void> setBiometricLogin({required bool on, required String localizedReason}) async {
    if (_currentData.isChangingBiometricLogin) return;
    emit(DataState.success(_currentData.copyWith(isChangingBiometricLogin: true)));
    final failure = on
        ? (await _biometricLogin.enable(localizedReason: localizedReason)).when(success: (_) => null, failure: (f) => f)
        : (await _biometricLogin.disable()).when(success: (_) => null, failure: (f) => f);
    final isOn = await _biometricLogin.isEnabled();
    if (isClosed) return;
    emit(DataState.success(_currentData.copyWith(isChangingBiometricLogin: false, isBiometricLoginOn: isOn)));
    if (failure != null) {
      dispatchEffect(ShowToastEffect(message: '', type: ToastType.error, errorData: failure.toErrorMessage()));
    }
  }

  /// Deletes the account. Returns true once it is gone and the local data is
  /// wiped; call [finishAccountDeletion] then. Returns false when it failed,
  /// with nothing removed.
  Future<bool> deleteAccount() async {
    if (_currentData.isDeletingAccount) return false;
    emit(DataState.success(_currentData.copyWith(isDeletingAccount: true)));
    final result = await _deleteAccount();
    if (isClosed) return result.isSuccess;
    emit(DataState.success(_currentData.copyWith(isDeletingAccount: false)));
    return result.isSuccess;
  }

  /// Signs the user out after [deleteAccount]: the router takes them to the
  /// login screen.
  void finishAccountDeletion() => _authentication.setUnauthenticated();

  /// Signs out. Writes not sent yet stay on the device for this account and
  /// go out when it signs in again (ADR-019). The device forgets the session
  /// even if this fails, so the user always ends up signed out.
  Future<void> logout() async {
    if (_currentData.isLoggingOut) return;
    emit(DataState.success(_currentData.copyWith(isLoggingOut: true)));
    final result = await _logout();
    if (!result.isSuccess) Log.w('SettingsCubit: logout reported an error; signing out anyway');
    _authentication.setUnauthenticated();
    if (isClosed) return;
    emit(DataState.success(_currentData.copyWith(isLoggingOut: false)));
  }

  SettingsData get _currentData => state.maybeWhen(
    success: (data) => data,
    orElse: () => const SettingsData(),
  );
}
