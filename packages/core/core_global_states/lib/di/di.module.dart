//@GeneratedMicroModule;CoreGlobalStatesPackageModule;package:core_global_states/di/di.module.dart
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'dart:async' as _i687;

import 'package:core_global_states/authentication_cubit.dart' as _i516;
import 'package:core_global_states/common_repository.dart' as _i815;
import 'package:core_global_states/config_cubit.dart' as _i0;
import 'package:core_global_states/consent_cubit.dart' as _i777;
import 'package:core_global_states/language_cubit.dart' as _i401;
import 'package:core_global_states/session_repository.dart' as _i890;
import 'package:core_global_states/theme_cubit.dart' as _i323;
import 'package:core_global_states/token_cache.dart' as _i38;
import 'package:core_storage_api/local_storage.dart' as _i572;
import 'package:injectable/injectable.dart' as _i526;

class CoreGlobalStatesPackageModule extends _i526.MicroPackageModule {
// initializes the registration of main-scope dependencies inside of GetIt
  @override
  _i687.FutureOr<void> init(_i526.GetItHelper gh) {
    gh.lazySingleton<_i0.ConfigCubit>(() => _i0.ConfigCubit());
    gh.lazySingleton<_i38.TokenCache>(() => _i38.TokenCache());
    gh.lazySingleton<_i777.ConsentCubit>(
        () => _i777.ConsentCubit(gh<_i572.LocalStorage>()));
    gh.singleton<_i401.LanguageCubit>(
        () => _i401.LanguageCubit(gh<_i815.CommonRepository>()));
    gh.singleton<_i323.ThemeCubit>(
        () => _i323.ThemeCubit(gh<_i815.CommonRepository>()));
    gh.lazySingleton<_i890.SessionRepository>(
      () => _i890.SessionRepository(gh<_i38.TokenCache>()),
      dispose: (i) => i.close(),
    );
    gh.lazySingleton<_i516.AuthenticationCubit>(
        () => _i516.AuthenticationCubit(gh<_i890.SessionRepository>()));
  }
}
