//@GeneratedMicroModule;FeatureAuthPackageModule;package:feature_auth/di/auth_di.module.dart
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'dart:async' as _i687;

import 'package:core_domain/core_domain.dart' as _i856;
import 'package:core_domain/services/i_app_integrity_service.dart' as _i932;
import 'package:core_domain/services/i_feature_toggle_service.dart' as _i633;
import 'package:core_global_states/authentication_cubit.dart' as _i516;
import 'package:core_global_states/session_repository.dart' as _i890;
import 'package:core_global_states/token_cache.dart' as _i38;
import 'package:core_network_api/i_rest_client.dart' as _i245;
import 'package:core_network_api/i_token_refresher.dart' as _i410;
import 'package:core_storage_api/local_storage.dart' as _i572;
import 'package:feature_auth/data/auth_token_refresher.dart' as _i346;
import 'package:feature_auth/data/biometric_login.dart' as _i29;
import 'package:feature_auth/data/remote/user_remote_data_source.dart' as _i602;
import 'package:feature_auth/data/repository/user_repository.dart' as _i103;
import 'package:feature_auth/data/session_starter.dart' as _i53;
import 'package:feature_auth/data/social_login.dart' as _i826;
import 'package:feature_auth/di/auth_module.dart' as _i224;
import 'package:feature_auth/presentation/cubit/login_cubit.dart' as _i364;
import 'package:feature_auth_api/feature_auth_api.dart' as _i628;
import 'package:flutter_base_core/infrastructure/notification/device_repository.dart'
    as _i326;
import 'package:flutter_base_core/network/outbox_account.dart' as _i259;
import 'package:flutter_base_core/services/i_biometric_service.dart' as _i281;
import 'package:flutter_base_core/storage/database/app_database.dart' as _i303;
import 'package:flutter_base_core/storage/database/daos/outbox_dao.dart'
    as _i824;
import 'package:injectable/injectable.dart' as _i526;

class FeatureAuthPackageModule extends _i526.MicroPackageModule {
// initializes the registration of main-scope dependencies inside of GetIt
  @override
  _i687.FutureOr<void> init(_i526.GetItHelper gh) {
    final authPackageModule = _$AuthPackageModule();
    gh.lazySingleton<_i628.SocialSignInProviders>(
        () => authPackageModule.socialSignInProviders);
    gh.lazySingleton<_i628.IStoreSubscription>(
        () => authPackageModule.storeSubscription);
    gh.lazySingleton<_i410.ITokenRefresher>(
        () => _i346.AuthTokenRefresher(gh<_i572.LocalStorage>()));
    gh.lazySingleton<_i602.UserRemoteDataSource>(
        () => _i602.UserRemoteDataSource(gh<_i245.IRestClient>()));
    gh.lazySingleton<_i628.IBiometricLogin>(() => _i29.BiometricLogin(
          gh<_i281.IBiometricService>(),
          gh<_i602.UserRemoteDataSource>(),
          gh<_i516.AuthenticationCubit>(),
          gh<_i856.IFeatureToggleService>(),
        ));
    gh.lazySingleton<_i103.UserRepositoryImpl>(() => _i103.UserRepositoryImpl(
          gh<_i572.LocalStorage>(),
          gh<_i602.UserRemoteDataSource>(),
          gh<_i303.LocalDatabase>(),
          gh<_i824.OutboxDao>(),
          gh<_i38.TokenCache>(),
          outboxAccount: gh<_i259.OutboxAccount>(),
          sessionRepository: gh<_i890.SessionRepository>(),
          biometrics: gh<_i281.IBiometricService>(),
        ));
    gh.lazySingleton<_i628.IAuthRepository>(
        () => authPackageModule.authRepository(gh<_i103.UserRepositoryImpl>()));
    gh.lazySingleton<_i628.IUserRepository>(
        () => authPackageModule.userRepository(gh<_i103.UserRepositoryImpl>()));
    gh.factory<_i628.LogoutUseCase>(() => authPackageModule.logoutUseCase(
          gh<_i628.IAuthRepository>(),
          gh<_i326.DeviceRepository>(),
        ));
    gh.factory<_i628.DeleteAccountUseCase>(
        () => authPackageModule.deleteAccountUseCase(
              gh<_i628.IAuthRepository>(),
              gh<_i326.DeviceRepository>(),
            ));
    gh.factory<_i364.LoginCubit>(() => _i364.LoginCubit(
          gh<_i628.IAuthRepository>(),
          gh<_i516.AuthenticationCubit>(),
          gh<_i326.DeviceRepository>(),
          gh<_i281.IBiometricService>(),
          gh<_i633.IFeatureToggleService>(),
          gh<_i932.IAppIntegrityService>(),
          socialLogin: gh<_i628.ISocialLogin>(),
        ));
    gh.lazySingleton<_i628.ISocialLogin>(() => _i826.SocialLogin(
          gh<_i628.SocialSignInProviders>(),
          gh<_i103.UserRepositoryImpl>(),
        ));
    gh.lazySingleton<_i628.ISessionStarter>(() => _i53.SessionStarter(
          gh<_i103.UserRepositoryImpl>(),
          gh<_i516.AuthenticationCubit>(),
          gh<_i932.IAppIntegrityService>(),
          gh<_i326.DeviceRepository>(),
        ));
  }
}

class _$AuthPackageModule extends _i224.AuthPackageModule {}
