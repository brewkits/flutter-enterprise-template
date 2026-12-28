//@GeneratedMicroModule;FeatureSplashPackageModule;package:feature_splash/di/splash_di.module.dart
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'dart:async' as _i687;

import 'package:core_domain/services/i_feature_toggle_service.dart' as _i633;
import 'package:core_global_states/authentication_cubit.dart' as _i516;
import 'package:core_global_states/common_repository.dart' as _i815;
import 'package:core_network_api/i_rest_client.dart' as _i245;
import 'package:feature_auth_api/feature_auth_api.dart' as _i628;
import 'package:feature_splash/presentation/splash_cubit.dart' as _i362;
import 'package:flutter_base_core/app/min_version_checker.dart' as _i625;
import 'package:flutter_base_core/network/pin_updater_service.dart' as _i319;
import 'package:flutter_base_core/services/i_biometric_service.dart' as _i281;
import 'package:injectable/injectable.dart' as _i526;

class FeatureSplashPackageModule extends _i526.MicroPackageModule {
// initializes the registration of main-scope dependencies inside of GetIt
  @override
  _i687.FutureOr<void> init(_i526.GetItHelper gh) {
    gh.factory<_i362.SplashCubit>(() => _i362.SplashCubit(
          gh<_i628.IUserRepository>(),
          gh<_i516.AuthenticationCubit>(),
          gh<_i815.CommonRepository>(),
          gh<_i633.IFeatureToggleService>(),
          gh<_i281.IBiometricService>(),
          gh<_i319.PinUpdaterService>(),
          gh<_i245.IRestClient>(),
          gh<_i625.MinVersionChecker>(),
        ));
  }
}
