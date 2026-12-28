// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// **************************************************************************
// InjectableConfigGenerator
// **************************************************************************

// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'package:core_global_states/di/di.module.dart' as _i733;
import 'package:feature_auth/di/auth_di.module.dart' as _i359;
import 'package:feature_home/di/home_di.module.dart' as _i114;
import 'package:feature_settings/di/settings_di.module.dart' as _i835;
import 'package:feature_splash/di/splash_di.module.dart' as _i45;
import 'package:flutter_base_core/di/di.module.dart' as _i669;
import 'package:flutter_base_core/router/i_navigation_service.dart' as _i0;
import 'package:flutter_base_ui/di/di.module.dart' as _i434;
import 'package:get_it/get_it.dart' as _i174;
import 'package:injectable/injectable.dart' as _i526;

import '../router/app_router.dart' as _i81;

extension GetItInjectableX on _i174.GetIt {
  // initializes the registration of main-scope dependencies inside of GetIt
  Future<_i174.GetIt> init({
    String? environment,
    _i526.EnvironmentFilter? environmentFilter,
  }) async {
    final gh = _i526.GetItHelper(this, environment, environmentFilter);
    await _i669.FlutterBaseCorePackageModule().init(gh);
    await _i733.CoreGlobalStatesPackageModule().init(gh);
    await _i434.FlutterBaseUiPackageModule().init(gh);
    await _i359.FeatureAuthPackageModule().init(gh);
    await _i114.FeatureHomePackageModule().init(gh);
    await _i835.FeatureSettingsPackageModule().init(gh);
    await _i45.FeatureSplashPackageModule().init(gh);
    gh.lazySingleton<_i0.INavigationService>(() => _i81.AppNavigationService());
    return this;
  }
}
