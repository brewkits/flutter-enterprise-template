import 'package:core_domain/services/i_feature_toggle_service.dart';
import 'package:core_domain/services/i_performance_service.dart';
import 'package:core_network_api/i_rest_client.dart';
import 'package:core_global_states/di/di.module.dart';
import 'package:feature_auth/di/auth_di.module.dart';
import 'package:feature_home/di/home_di.module.dart';
import 'package:feature_settings/di/settings_di.module.dart';
import 'package:feature_splash/di/splash_di.module.dart';
import 'package:flutter_base_runtime/app_extensions.dart';
import 'package:flutter_base_runtime/di/di.config.dart';
import 'package:flutter_base_core/app/core_global.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_core/constants/overrideable_environment.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/di/di.module.dart';
import 'package:flutter_base_core/network/outbox_account.dart';
import 'package:flutter_base_core/network/outbox_sync_worker.dart';
import 'package:flutter_base_core/network/pinning_store.dart';
import 'package:flutter_base_core/app/app_status_repository.dart';
import 'package:flutter_base_core/network/rest_client.dart';
import 'package:flutter_base_core/network/token_refresh_lease.dart';
import 'package:flutter_base_core/storage/database/daos/outbox_dao.dart';
import 'package:flutter_base_core/network/session_repository.dart';
import 'package:flutter_base_core/network/token_cache.dart';
import 'package:flutter_base_core/presentation/global_states/language_cubit.dart';
import 'package:flutter_base_core/storage/database/app_database.dart';
import 'package:flutter_base_core/storage/database/daos/api_cache_dao.dart';
import 'package:flutter_base_core/storage/local_storage/local_storage.dart';
import 'package:flutter_base_core/utils/device_util.dart';
import 'package:flutter_base_ui/di/di.module.dart';
import 'package:injectable/injectable.dart';

/// Captured once on first [setupDI] call so Phoenix rebirth can reset
/// [environment] to the compile-time value before re-applying the persisted
/// URL override — prevents stacking [OverrideableEnvironment] wrappers.
IEnvironment? _baseEnvironment;

/// True after the first [setupDI] call; used to reset GetIt on Phoenix rebirth.
bool _diInitialized = false;

/// Bootstrap the dependency injection container.
///
/// Safe to call multiple times (Phoenix rebirth): resets GetIt before
/// re-registering. Uses Injectable's [MicroPackageModule] composition — each
/// package owns its DI registrations in its generated `.module.dart`.
@InjectableInit(
  preferRelativeImports: true,
  // Only the modules listed below. In this pub workspace the generator would
  // otherwise pull in every micro-package module it finds, including the
  // example features in examples/packages, which this app must not depend on.
  includeMicroPackages: false,
  externalPackageModulesBefore: [
    ExternalModule(FlutterBaseCorePackageModule),
    ExternalModule(CoreGlobalStatesPackageModule),
    ExternalModule(FlutterBaseUiPackageModule),
    ExternalModule(FeatureAuthPackageModule),
    ExternalModule(FeatureHomePackageModule),
    ExternalModule(FeatureSettingsPackageModule),
    ExternalModule(FeatureSplashPackageModule),
  ],
)
Future<void> setupDI() async {
  // Capture compile-time environment once; restore before each init so
  // Phoenix rebirth doesn't stack OverrideableEnvironment wrappers.
  _baseEnvironment ??= environment;
  environment = _baseEnvironment!;

  // Reset GetIt on rebirth so singletons can be re-registered cleanly.
  if (_diInitialized) {
    await di.reset();
  }

  await GetItInjectableX(di).init();
  _diInitialized = true;
  await appExtensions.applyOverridesTo(di);

  // Wait for DI pre-resolves to be ready.
  await di.allReady();

  // Two-phase init: injectable's code generator does not handle mixed
  // sync/@preResolve-async constructor deps, so RestClient is initialized
  // explicitly here after all async deps are guaranteed ready.
  // The _requireInitialized guard in RestClient throws StateError if any code
  // accidentally calls getDio() before this point.
  final storage = di.get<LocalStorage>();

  final pinningStore = di.get<PinningStore>()
    ..addBaseline(appExtensions.pinnedCertificates);
  // At the same time: the first screen waits for all of them.
  await Future.wait([
    _applyDebugApiUrlOverride(storage),
    // Any OTA fingerprints kept from a previous session, so they are active
    // before the first pinned request fires.
    pinningStore.loadFromStorage(storage),
    // Remote Config defaults, so flags can be read before the first
    // fetchAndActivate() call in SplashCubit.
    di.get<IFeatureToggleService>().init(),
  ]);

  (di.get<IRestClient>() as RestClient).init(
    RestClientConfig(
      localStorage: di.get<LocalStorage>(),
      refresher: di.get(),
      tokenCache: di.get<TokenCache>(),
      sessionRepository: di.get<SessionRepository>(),
      deviceUtil: di.get<DeviceUtil>(),
      languageCubit: di.get<LanguageCubit>(),
      pinningStore: pinningStore,
      outboxDao: di.get<OutboxDao>(),
      apiCacheDao: di.get<ApiCacheDao>(),
      performanceService: di.get<IPerformanceService>(),
      outboxAccount: di.get<OutboxAccount>(),
      appStatusRepository: di.get<AppStatusRepository>(),
      tokenRefreshLease: TokenRefreshLease(di.get<LocalDatabase>()),
    ),
  );

  // Start the background sync worker.
  di.get<OutboxSyncWorker>();
}

/// Headless DI bootstrapping for background isolate.
/// Avoids loading UI dependencies (Firebase, SDUI, ViewModels).
Future<void> setupHeadlessDI() async {
  _baseEnvironment ??= environment;
  environment = _baseEnvironment!;

  if (_diInitialized) {
    await di.reset();
  }

  await GetItInjectableX(di).init();
  _diInitialized = true;
  await appExtensions.applyOverridesTo(di);

  await di.allReady();

  final storage = di.get<LocalStorage>();

  // Same API host as the foreground app, or queued writes made against a
  // debug override would be replayed against the compile-time host.
  await _applyDebugApiUrlOverride(storage);

  final pinningStore = di.get<PinningStore>()
    ..addBaseline(appExtensions.pinnedCertificates);
  await pinningStore.loadFromStorage(storage);

  // 2. Initialize network & database dependencies ONLY
  (di.get<IRestClient>() as RestClient).init(
    RestClientConfig(
      localStorage: storage,
      refresher: di.get(),
      tokenCache: di.get<TokenCache>(),
      sessionRepository: di.get<SessionRepository>(),
      deviceUtil: di.get<DeviceUtil>(),
      languageCubit: di.get<LanguageCubit>(),
      pinningStore: pinningStore,
      outboxDao: di.get<OutboxDao>(),
      apiCacheDao: di.get<ApiCacheDao>(),
      performanceService: di.get<IPerformanceService>(),
      outboxAccount: di.get<OutboxAccount>(),
      appStatusRepository: di.get<AppStatusRepository>(),
      tokenRefreshLease: TokenRefreshLease(di.get<LocalDatabase>()),
    ),
  );

  // Note: We deliberately SKIP _initPushNotifications, RemoteConfig, and SDUI renderer
  // because they require full Flutter UI bindings and context.
}

/// Applies the runtime API URL override (debug/QA secret menu). Production is
/// never overrideable, to prevent accidental staging traffic in prod builds.
Future<void> _applyDebugApiUrlOverride(LocalStorage storage) async {
  if (environment.flavor == Flavor.production) return;
  final overrideUrl = await storage.read<String>(
    StorageKey.debugApiUrlOverride,
  );
  if (overrideUrl != null && overrideUrl.isNotEmpty) {
    environment = OverrideableEnvironment(
      base: environment,
      overrideApiUrl: overrideUrl,
    );
  }
}
