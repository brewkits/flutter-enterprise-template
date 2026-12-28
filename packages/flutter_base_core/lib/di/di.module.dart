//@GeneratedMicroModule;FlutterBaseCorePackageModule;package:flutter_base_core/di/di.module.dart
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'dart:async' as _i687;

import 'package:core_domain/services/i_app_integrity_service.dart' as _i932;
import 'package:core_domain/services/i_feature_toggle_service.dart' as _i633;
import 'package:core_domain/services/i_performance_service.dart' as _i453;
import 'package:core_network/di/di.module.dart' as _i274;
import 'package:core_network_api/i_rest_client.dart' as _i245;
import 'package:core_storage/di/di.module.dart' as _i895;
import 'package:core_storage_api/local_storage.dart' as _i572;
import 'package:core_utils/di/di.module.dart' as _i732;
import 'package:flutter_base_core/app/app_status_repository.dart' as _i675;
import 'package:flutter_base_core/app/min_version_checker.dart' as _i625;
import 'package:flutter_base_core/infrastructure/analytics/i_analytics_service.dart'
    as _i577;
import 'package:flutter_base_core/infrastructure/media/media_remote_data_source.dart'
    as _i125;
import 'package:flutter_base_core/infrastructure/media/media_repository.dart'
    as _i297;
import 'package:flutter_base_core/infrastructure/notification/device_remote_data_source.dart'
    as _i466;
import 'package:flutter_base_core/infrastructure/notification/device_repository.dart'
    as _i326;
import 'package:flutter_base_core/infrastructure/performance/noop_performance_service.dart'
    as _i450;
import 'package:flutter_base_core/infrastructure/performance/rum_service.dart'
    as _i688;
import 'package:flutter_base_core/services/analytics_service.dart' as _i56;
import 'package:flutter_base_core/services/app_link_handler.dart' as _i725;
import 'package:flutter_base_core/services/biometric_service_impl.dart'
    as _i295;
import 'package:flutter_base_core/services/biometric_vault.dart' as _i991;
import 'package:flutter_base_core/services/experiment_service.dart' as _i347;
import 'package:flutter_base_core/services/feature_toggle_service.dart' as _i91;
import 'package:flutter_base_core/services/i_biometric_service.dart' as _i281;
import 'package:flutter_base_core/services/no_device_checks_integrity_service.dart'
    as _i301;
import 'package:flutter_base_core/services/push_notification_service.dart'
    as _i1001;
import 'package:flutter_base_core/storage/local_storage/local_storage.dart'
    as _i1070;
import 'package:flutter_base_core/utils/date_time_utils.dart' as _i493;
import 'package:injectable/injectable.dart' as _i526;

class FlutterBaseCorePackageModule extends _i526.MicroPackageModule {
// initializes the registration of main-scope dependencies inside of GetIt
  @override
  _i687.FutureOr<void> init(_i526.GetItHelper gh) async {
    await _i732.CoreUtilsPackageModule().init(gh);
    await _i895.CoreStoragePackageModule().init(gh);
    await _i274.CoreNetworkPackageModule().init(gh);
    gh.lazySingleton<_i688.RumService>(() => _i688.RumService());
    gh.lazySingleton<_i725.AppLinkHandler>(
      () => _i725.AppLinkHandler(),
      dispose: (i) => i.dispose(),
    );
    gh.lazySingleton<_i493.LocalizedDateTimeUtils>(
        () => _i493.LocalizedDateTimeUtils());
    gh.lazySingleton<_i453.IPerformanceService>(
        () => _i450.NoopPerformanceService());
    gh.lazySingleton<_i577.IAnalyticsService>(
        () => _i577.NoopAnalyticsService());
    gh.lazySingleton<_i932.IAppIntegrityService>(
        () => _i301.NoDeviceChecksIntegrityService());
    gh.lazySingleton<_i1001.IPushNotificationService>(
        () => _i1001.NoopPushNotificationService());
    gh.lazySingleton<_i633.IFeatureToggleService>(
        () => _i91.LocalFeatureToggleService(gh<_i572.LocalStorage>()));
    gh.lazySingleton<_i991.BiometricVault>(
        () => _i991.SecureStorageBiometricVault());
    gh.lazySingleton<_i125.MediaRemoteDataSource>(
        () => _i125.MediaRemoteDataSource(gh<_i245.IRestClient>()));
    gh.lazySingleton<_i466.DeviceRemoteDataSource>(
        () => _i466.DeviceRemoteDataSource(gh<_i245.IRestClient>()));
    gh.lazySingleton<_i56.AnalyticsService>(
        () => _i56.AnalyticsService(gh<_i577.IAnalyticsService>()));
    gh.lazySingleton<_i347.ExperimentService>(() => _i347.ExperimentService(
          gh<_i633.IFeatureToggleService>(),
          gh<_i56.AnalyticsService>(),
        ));
    gh.lazySingletonAsync<_i625.MinVersionChecker>(
      () => _i625.MinVersionChecker.create(
        gh<_i633.IFeatureToggleService>(),
        gh<_i675.AppStatusRepository>(),
      ),
      dispose: (i) => i.unregisterLifecycleObserver(),
    );
    await gh.singletonAsync<_i326.DeviceRepository>(
      () => _i326.DeviceRepositoryImpl.create(
        gh<_i466.DeviceRemoteDataSource>(),
        gh<_i1070.LocalStorage>(),
      ),
      preResolve: true,
    );
    gh.lazySingleton<_i281.IBiometricService>(() => _i295.BiometricServiceImpl(
          gh<_i572.LocalStorage>(),
          gh<_i991.BiometricVault>(),
        ));
    gh.lazySingleton<_i297.MediaRepository>(
        () => _i297.MediaRepositoryImpl(gh<_i125.MediaRemoteDataSource>()));
  }
}
