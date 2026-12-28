//@GeneratedMicroModule;FeatureKitchenPackageModule;package:feature_kitchen/di/kitchen_di.module.dart
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'dart:async' as _i687;

import 'package:core_network_api/i_rest_client.dart' as _i245;
import 'package:feature_kitchen/data/kitchen_remote_data_source.dart' as _i130;
import 'package:feature_kitchen/presentation/kitchen_board_cubit.dart' as _i803;
import 'package:injectable/injectable.dart' as _i526;

class FeatureKitchenPackageModule extends _i526.MicroPackageModule {
// initializes the registration of main-scope dependencies inside of GetIt
  @override
  _i687.FutureOr<void> init(_i526.GetItHelper gh) {
    gh.lazySingleton<_i130.KitchenRemoteDataSource>(
        () => _i130.KitchenRemoteDataSourceImpl(gh<_i245.IRestClient>()));
    gh.factory<_i803.KitchenBoardCubit>(
        () => _i803.KitchenBoardCubit(gh<_i130.KitchenRemoteDataSource>()));
  }
}
