//@GeneratedMicroModule;FeatureSettingsPackageModule;package:feature_settings/di/settings_di.module.dart
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'dart:async' as _i687;

import 'package:core_global_states/authentication_cubit.dart' as _i516;
import 'package:core_global_states/consent_cubit.dart' as _i777;
import 'package:feature_auth_api/feature_auth_api.dart' as _i628;
import 'package:feature_settings/presentation/cubit/settings_cubit.dart'
    as _i207;
import 'package:injectable/injectable.dart' as _i526;

class FeatureSettingsPackageModule extends _i526.MicroPackageModule {
// initializes the registration of main-scope dependencies inside of GetIt
  @override
  _i687.FutureOr<void> init(_i526.GetItHelper gh) {
    gh.factory<_i207.SettingsCubit>(() => _i207.SettingsCubit(
          gh<_i777.ConsentCubit>(),
          gh<_i516.AuthenticationCubit>(),
          gh<_i628.DeleteAccountUseCase>(),
          gh<_i628.LogoutUseCase>(),
          gh<_i628.IBiometricLogin>(),
          storeSubscription: gh<_i628.IStoreSubscription>(),
        ));
  }
}
