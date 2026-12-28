//@GeneratedMicroModule;FeaturePosPackageModule;package:feature_pos/di/quay_di.module.dart
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'dart:async' as _i687;

import 'package:connectivity_plus/connectivity_plus.dart' as _i895;
import 'package:core_global_states/session_repository.dart' as _i890;
import 'package:core_network_api/i_rest_client.dart' as _i245;
import 'package:feature_auth_api/feature_auth_api.dart' as _i628;
import 'package:feature_pos/data/local/quay_database.dart' as _i951;
import 'package:feature_pos/data/platform/background_delivery.dart' as _i23;
import 'package:feature_pos/data/remote/shop_remote_data_source.dart' as _i325;
import 'package:feature_pos/data/repository/quay_repository.dart' as _i334;
import 'package:feature_pos/presentation/orders/orders_cubit.dart' as _i232;
import 'package:feature_pos/presentation/quay_session_cubit.dart' as _i574;
import 'package:feature_pos/presentation/sell/sell_cubit.dart' as _i52;
import 'package:feature_pos/presentation/shift/shift_report_cubit.dart'
    as _i666;
import 'package:flutter_base_core/network/outbox_account.dart' as _i259;
import 'package:flutter_base_core/network/outbox_sync_worker.dart' as _i805;
import 'package:flutter_base_core/services/analytics_service.dart' as _i56;
import 'package:flutter_base_core/services/push_notification_service.dart'
    as _i1001;
import 'package:flutter_base_core/storage/database/daos/outbox_dao.dart'
    as _i824;
import 'package:flutter_base_core/storage/database/database_key_provider.dart'
    as _i937;
import 'package:injectable/injectable.dart' as _i526;

class FeaturePosPackageModule extends _i526.MicroPackageModule {
// initializes the registration of main-scope dependencies inside of GetIt
  @override
  _i687.FutureOr<void> init(_i526.GetItHelper gh) {
    gh.lazySingleton<_i334.OutboxSyncTrigger>(() => _i334.OutboxSyncTrigger(
          gh<_i805.OutboxSyncWorker>(),
          gh<_i895.Connectivity>(),
        ));
    gh.lazySingleton<_i325.ShopRemoteDataSource>(
        () => _i325.ShopRemoteDataSourceImpl(gh<_i245.IRestClient>()));
    gh.lazySingleton<_i951.QuayDatabase>(
      () => _i951.QuayDatabase(gh<_i937.DatabaseKeyProvider>()),
      dispose: (i) => i.dispose(),
    );
    gh.lazySingleton<_i23.BackgroundDelivery>(
        () => _i23.BackgroundDelivery(gh<_i1001.IPushNotificationService>()));
    gh.lazySingleton<_i334.QuayRepository>(() => _i334.QuayRepository(
          gh<_i951.QuayDatabase>(),
          gh<_i325.ShopRemoteDataSource>(),
          gh<_i824.OutboxDao>(),
          gh<_i334.OutboxSyncTrigger>(),
          account: gh<_i259.OutboxAccount>(),
        ));
    gh.factory<_i232.OrdersCubit>(
        () => _i232.OrdersCubit(gh<_i334.QuayRepository>()));
    gh.factory<_i666.ShiftReportCubit>(
        () => _i666.ShiftReportCubit(gh<_i334.QuayRepository>()));
    gh.lazySingleton<_i574.QuaySessionCubit>(() => _i574.QuaySessionCubit(
          gh<_i334.QuayRepository>(),
          gh<_i895.Connectivity>(),
          gh<_i23.BackgroundDelivery>(),
          sessions: gh<_i890.SessionRepository>(),
          logout: gh<_i628.LogoutUseCase>(),
        ));
    gh.factory<_i52.SellCubit>(() => _i52.SellCubit(
          gh<_i334.QuayRepository>(),
          analytics: gh<_i56.AnalyticsService>(),
        ));
  }
}
