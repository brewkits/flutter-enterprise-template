//@GeneratedMicroModule;FeatureHomePackageModule;package:feature_home/di/home_di.module.dart
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'dart:async' as _i687;

import 'package:core_global_states/authentication_cubit.dart' as _i516;
import 'package:core_network_api/i_rest_client.dart' as _i245;
import 'package:feature_home/data/remote/home_remote_data_source.dart'
    as _i1041;
import 'package:feature_home/data/repository/home_repository.dart' as _i500;
import 'package:feature_home/domain/repositories/home_repository.dart'
    as _i1002;
import 'package:feature_home/domain/use_cases/get_home_data_use_case.dart'
    as _i843;
import 'package:feature_home/presentation/home_cubit.dart' as _i699;
import 'package:injectable/injectable.dart' as _i526;

class FeatureHomePackageModule extends _i526.MicroPackageModule {
// initializes the registration of main-scope dependencies inside of GetIt
  @override
  _i687.FutureOr<void> init(_i526.GetItHelper gh) {
    gh.lazySingleton<_i1041.HomeRemoteDataSource>(
        () => _i1041.HomeRemoteDataSourceImpl(gh<_i245.IRestClient>()));
    gh.lazySingleton<_i500.HomeRepository>(
        () => _i500.HomeRepositoryImpl(gh<_i1041.HomeRemoteDataSource>()));
    gh.factory<_i843.GetHomeDataUseCase>(
        () => _i843.GetHomeDataUseCase(gh<_i1002.HomeRepository>()));
    gh.factory<_i699.HomeCubit>(() => _i699.HomeCubit(
          gh<_i516.AuthenticationCubit>(),
          gh<_i843.GetHomeDataUseCase>(),
        ));
  }
}
