//@GeneratedMicroModule;FeaturePartnerDemoPackageModule;package:feature_partner_demo/di/partner_demo_di.module.dart
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'dart:async' as _i687;

import 'package:core_domain/services/i_performance_service.dart' as _i453;
import 'package:core_network_api/i_rest_client.dart' as _i245;
import 'package:feature_partner_demo/data/remote/partner_demo_remote_data_source.dart'
    as _i45;
import 'package:feature_partner_demo/data/repository/partner_demo_repository.dart'
    as _i52;
import 'package:feature_partner_demo/domain/repositories/partner_demo_repository.dart'
    as _i159;
import 'package:feature_partner_demo/domain/use_cases/get_partner_demo_data_use_case.dart'
    as _i306;
import 'package:feature_partner_demo/presentation/partner_demo_cubit.dart'
    as _i332;
import 'package:injectable/injectable.dart' as _i526;

class FeaturePartnerDemoPackageModule extends _i526.MicroPackageModule {
// initializes the registration of main-scope dependencies inside of GetIt
  @override
  _i687.FutureOr<void> init(_i526.GetItHelper gh) {
    gh.lazySingleton<_i45.PartnerDemoRemoteDataSource>(
        () => _i45.PartnerDemoRemoteDataSourceImpl(gh<_i245.IRestClient>()));
    gh.lazySingleton<_i159.PartnerDemoRepository>(() =>
        _i52.PartnerDemoRepositoryImpl(gh<_i45.PartnerDemoRemoteDataSource>()));
    gh.factory<_i306.GetPartnerDemoDataUseCase>(() =>
        _i306.GetPartnerDemoDataUseCase(gh<_i159.PartnerDemoRepository>()));
    gh.factory<_i332.PartnerDemoCubit>(() => _i332.PartnerDemoCubit(
          gh<_i306.GetPartnerDemoDataUseCase>(),
          gh<_i453.IPerformanceService>(),
        ));
  }
}
