//@GeneratedMicroModule;CoreNetworkPackageModule;package:core_network/di/di.module.dart
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'dart:async' as _i687;

import 'package:connectivity_plus/connectivity_plus.dart' as _i895;
import 'package:core_global_states/token_cache.dart' as _i38;
import 'package:core_network/app_setting_remote_data_source.dart' as _i665;
import 'package:core_network/app_status_repository.dart' as _i791;
import 'package:core_network/common_repository.dart' as _i325;
import 'package:core_network/di/connectivity_module.dart' as _i74;
import 'package:core_network/ota/module_registry_service.dart' as _i500;
import 'package:core_network/outbox_account.dart' as _i134;
import 'package:core_network/outbox_monitor.dart' as _i879;
import 'package:core_network/outbox_notice.dart' as _i891;
import 'package:core_network/outbox_purposes.dart' as _i135;
import 'package:core_network/outbox_sync_worker.dart' as _i950;
import 'package:core_network/pin_updater_service.dart' as _i40;
import 'package:core_network/pinning_store.dart' as _i989;
import 'package:core_network/rest_client.dart' as _i42;
import 'package:core_network_api/i_rest_client.dart' as _i245;
import 'package:core_storage/database/app_database.dart' as _i437;
import 'package:core_storage_api/local_storage.dart' as _i572;
import 'package:injectable/injectable.dart' as _i526;

class CoreNetworkPackageModule extends _i526.MicroPackageModule {
// initializes the registration of main-scope dependencies inside of GetIt
  @override
  _i687.FutureOr<void> init(_i526.GetItHelper gh) {
    final connectivityModule = _$ConnectivityModule();
    gh.lazySingleton<_i791.AppStatusRepository>(
      () => _i791.AppStatusRepository(),
      dispose: (i) => i.close(),
    );
    gh.lazySingleton<_i895.Connectivity>(() => connectivityModule.connectivity);
    gh.lazySingleton<_i989.PinningStore>(() => _i989.PinningStore());
    gh.lazySingleton<_i879.OutboxMonitor>(() => _i879.OutboxMonitor(
          gh<_i437.LocalDatabase>(),
          account: gh<_i134.OutboxAccount>(),
        ));
    gh.lazySingleton<_i135.OutboxPurposes>(() => _i135.OutboxPurposes(
          gh<_i437.LocalDatabase>(),
          account: gh<_i134.OutboxAccount>(),
        ));
    gh.lazySingleton<_i891.IOutboxNoticeSink>(
        () => _i891.LogOutboxNoticeSink());
    gh.lazySingleton<_i40.PinUpdaterService>(() => _i40.PinUpdaterService(
          gh<_i989.PinningStore>(),
          gh<_i572.LocalStorage>(),
        ));
    gh.lazySingleton<_i245.IRestClient>(
        () => _i42.RestClient(gh<_i895.Connectivity>()));
    gh.lazySingleton<_i134.OutboxAccount>(() => _i134.OutboxAccount(
          gh<_i572.LocalStorage>(),
          gh<_i38.TokenCache>(),
        ));
    gh.lazySingleton<_i950.OutboxSyncWorker>(
      () => _i950.OutboxSyncWorker(
        gh<_i437.LocalDatabase>(),
        gh<_i245.IRestClient>(),
        gh<_i895.Connectivity>(),
        noticeSink: gh<_i891.IOutboxNoticeSink>(),
        account: gh<_i134.OutboxAccount>(),
        tokenCache: gh<_i38.TokenCache>(),
      ),
      dispose: (i) => i.dispose(),
    );
    gh.lazySingleton<_i665.AppSettingRemoteDataSource>(
        () => _i665.AppSettingRemoteDataSource(gh<_i245.IRestClient>()));
    gh.lazySingleton<_i500.IModuleRegistryService>(
        () => _i500.ModuleRegistryServiceImpl(gh<_i245.IRestClient>()));
    gh.singleton<_i325.CommonRepository>(() => _i325.CommonRepositoryImpl(
          gh<_i572.LocalStorage>(),
          gh<_i665.AppSettingRemoteDataSource>(),
        ));
  }
}

class _$ConnectivityModule extends _i74.ConnectivityModule {}
