//@GeneratedMicroModule;FeatureCockpitPackageModule;package:feature_cockpit/di/cockpit_di.module.dart
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'dart:async' as _i687;

import 'package:core_network_api/i_rest_client.dart' as _i245;
import 'package:feature_cockpit/data/mock_control_client.dart' as _i798;
import 'package:feature_cockpit/data/outbox_feed.dart' as _i1020;
import 'package:feature_cockpit/presentation/cockpit_cubit.dart' as _i289;
import 'package:flutter_base_core/storage/database/daos/outbox_dao.dart'
    as _i824;
import 'package:injectable/injectable.dart' as _i526;

class FeatureCockpitPackageModule extends _i526.MicroPackageModule {
// initializes the registration of main-scope dependencies inside of GetIt
  @override
  _i687.FutureOr<void> init(_i526.GetItHelper gh) {
    gh.lazySingleton<_i798.MockControlClient>(
        () => _i798.DioMockControlClient(gh<_i245.IRestClient>()));
    gh.lazySingleton<_i1020.OutboxFeed>(
        () => _i1020.DaoOutboxFeed(gh<_i824.OutboxDao>()));
    gh.factory<_i289.CockpitCubit>(() => _i289.CockpitCubit(
          gh<_i798.MockControlClient>(),
          gh<_i1020.OutboxFeed>(),
        ));
  }
}
