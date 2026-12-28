import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_runtime/app/my_app.dart';
import 'package:flutter_base_runtime/app_extensions.dart';
import 'package:flutter_base_runtime/router/app_router.dart';
import 'package:flutter_base_runtime/bootstrap/background_outbox_sync.dart';
import 'package:flutter_base_runtime/di/di.dart';
import 'package:flutter_base_runtime/error_screens/error_screens.dart';
import 'package:flutter_base_runtime/integration.dart';
import 'package:flutter_base_runtime/privacy/consent_flow.dart';
import 'package:flutter_base_core/app/app_status_repository.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_core/app/min_version_checker.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/network/interceptor/offline_cache_interceptor.dart';
import 'package:flutter_base_core/network/ota/module_registry_service.dart';
import 'package:flutter_base_core/network/outbox_sync_worker.dart';
import 'package:flutter_base_core/network/background_sync_scheduler.dart';
import 'package:flutter_base_core/services/app_link_handler.dart';
import 'package:flutter_base_core/services/push_notification_service.dart';
import 'package:flutter_base_core/storage/database/daos/api_cache_dao.dart';
import 'package:flutter_base_core/logger/debug_log_tree.dart';
import 'package:flutter_base_core/logger/pii_redacting_tree.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:flutter_base_ui/sdui/sdui_renderer.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:flutter_phoenix/flutter_phoenix.dart';
import 'package:flutter_base_core/observer/app_bloc_observer.dart';
import 'package:go_router/go_router.dart';
import 'package:core_global_states/core_global_states.dart';
import 'package:flutter_base_core/utils/screen_protector.dart';
import 'package:flutter_base_core/utils/tti_tracker.dart';
import 'package:flutter_base_core/infrastructure/performance/rum_service.dart';

/// Stateful bootstrap widget owned by Phoenix.
///
/// [initState] runs [_bootstrap] (DI + config + router) and builds the
/// router. On [Phoenix.rebirth], Phoenix re-creates this widget with a new
/// key so [initState] runs again — [setupDI] resets GetIt and re-reads any
/// persisted overrides (e.g. a new API URL saved in the debug menu).
class AppBootstrap extends StatefulWidget {
  const AppBootstrap({super.key});

  @override
  State<AppBootstrap> createState() => _AppBootstrapState();
}

class _AppBootstrapState extends State<AppBootstrap> {
  GoRouter? _router;
  Widget? _child;
  bool _isBootstrapping = false;
  StreamSubscription<String>? _appLinkSub;

  @override
  void initState() {
    super.initState();
    unawaited(_bootstrap());
  }

  /// Runs [_bootstrapSteps]; a failure shows [BootstrapErrorApp] instead of
  /// leaving the user on the splash screen with no way forward.
  Future<void> _bootstrap() async {
    try {
      await _bootstrapSteps();
    } on Object catch (e, stack) {
      Log.e('AppBootstrap: start-up failed', error: e, stackTrace: stack);
      FlutterNativeSplash.remove();
      if (mounted) {
        setState(
          () => _child = BootstrapErrorApp(
            onRetry: () => Phoenix.rebirth(context),
          ),
        );
      }
    }
  }

  Future<void> _bootstrapSteps() async {
    _isBootstrapping = true;
    Log.d('AppBootstrap: starting bootstrap');

    // ── Initialise DI ────────────────────────────────────────────────────────
    // Single init point — avoids the double-init pattern that was in main().
    await setupDI();
    await appExtensions.applyTo(di);
    TtiTracker.setRumService(di.get<RumService>());
    Log.d('AppBootstrap: DI ready');

    // ── Telemetry consent ────────────────────────────────────────────────────
    // The user's analytics and crash-report choices, before anything sends.
    await startConsent(di, appExtensions);

    // ── Global BLoC Observer ─────────────────────────────────────────────────
    Bloc.observer = AppBlocObserver();

    // ── Global Error Handlers ────────────────────────────────────────────────
    FlutterError.onError = (details) {
      FlutterError.presentError(details);
      if (!kDebugMode) reportFlutterErrorToIntegrations(details);
    };

    // Single assignment — no duplicate ErrorWidget.builder override.
    ErrorWidget.builder =
        (details) => CrashFeedbackScreen(details: details);


    // ── App config (language + theme + screen protection) ──────────────────
    try {
      await _initConfigApp().timeout(
        const Duration(seconds: 10),
        onTimeout: () => Log.d('AppBootstrap: app config timed out'),
      );
    } on Object catch (e, stack) {
      Log.e('AppBootstrap: _initConfigApp failed', error: e, stackTrace: stack);
    }

    // ── Build router ─────────────────────────────────────────────────────────
    Log.d('AppBootstrap: building router');
    try {
      _router = buildAppRouter(
        di.get<AuthenticationCubit>(),
        di.get<AppStatusRepository>(),
        extraRoutes: appExtensions.routes,
        openPaths: appExtensions.openRoutes.toSet(),
        homeRoutes: appExtensions.homeRoutes,
        authRoutes: appExtensions.authRoutes,
        loginFooter: appExtensions.loginFooter,
        guestLocation: appExtensions.guestLocation,
      );
      // Registered so non-widget code (push notification taps, deep links)
      // can navigate via `di.get<GoRouter>()` without a BuildContext.
      // setupDI()'s di.reset() already cleared any prior registration from a
      // previous Phoenix.rebirth(), so this is always a fresh registration.
      di.registerSingleton<GoRouter>(_router!);
    } on Object catch (e, stack) {
      Log.e('AppBootstrap: buildAppRouter failed', error: e, stackTrace: stack);
      rethrow;
    }

    // ── Push Notifications ───────────────────────────────────────────────────
    // Run AFTER the router is built so notification taps can navigate.
    await _initPushNotifications();

    // ── Deep Links (Universal Links / App Links / custom scheme) ────────────
    // Run AFTER the router is built so incoming links can navigate. Native
    // config (iOS associated-domains, Android intent-filter + hosted
    // assetlinks.json) is a separate manual step — see AppLinkHandler's doc.
    _appLinkSub = await _initAppLinks();

    // ── Min Version Checker ──────────────────────────────────────────────────
    // Re-runs check() on every app-resume from background, not just cold
    // start — without this, an active session wouldn't be blocked by an
    // emergency min-version bump until the user fully restarts the app.
    // getAsync: it is registered async (it needs DeviceUtil) and allReady() does
    // not resolve lazy singletons, so a plain get() threw here and left the app
    // on the bootstrap spinner.
    (await di.getAsync<MinVersionChecker>()).registerLifecycleObserver();

    // ── Offline Queue Worker ─────────────────────────────────────────────────
    // Instantiate the singleton so it begins listening to connectivity changes
    // and syncs any outbox items created while offline.
    di.get<OutboxSyncWorker>();

    // ── API Offline Cache Housekeeping ───────────────────────────────────────
    // Best-effort, fire-and-forget: sweep out cache rows older than
    // OfflineCacheInterceptor.maxCacheAge so the table doesn't grow
    // unbounded (an endpoint with variable path/query params produces a
    // permanent row per unique combination otherwise — see ApiCacheDao's
    // deleteExpired doc comment).
    unawaited(_cleanUpExpiredApiCache());

    // ── Integrations: start-up finished ──────────────────────────────────────
    // Before the app is shown: device security starts watching here.
    await forEachIntegration('onStarted', (i) => i.onStarted(di));

    // The app is ready. What follows is not needed for the first screen, so
    // the user does not wait for it.
    if (_isBootstrapping && mounted) {
      setState(() => _child = MyApp(router: _router!));
    }

    // ── Background Sync (survives app kill) ────────────────────────────────
    // Initialize native_workmanager and register periodic outbox sync.
    // The callback runs in a headless Flutter engine with plugins registered
    // (secure storage, path_provider, connectivity and the integrations'), so it costs
    // more memory than a plain Dart isolate — see BackgroundSyncScheduler.
    try {
      await BackgroundSyncScheduler.initialize(
        appExtensions.backgroundSync ?? _outboxSyncCallback,
      );
      await BackgroundSyncScheduler.registerPeriodicSync();
    } on Object catch (e, stack) {
      Log.e('AppBootstrap: BackgroundSyncScheduler init failed', error: e, stackTrace: stack);
    }
  }

  @override
  void dispose() {
    _isBootstrapping = false;
    _router?.dispose();
    _appLinkSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Minimal spinner while bootstrapping (covers the rebirth gap after the
    // native splash has already been removed on first boot).
    if (_child == null) {
      return const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }
    return _child!;
  }
}

// ── Private helpers ───────────────────────────────────────────────────────────

void _openLink(String location) => openLink(
  di.get<GoRouter>(),
  location,
  di.get<AuthenticationCubit>(),
  openPaths: {...appExtensions.openRoutes, ?appExtensions.guestLocation},
  guestLocation: appExtensions.guestLocation,
);

Future<void> _initPushNotifications() async {
  try {
    final pushService = di.get<IPushNotificationService>();
    await pushService.initialize();
    // The permission prompt itself waits for the first screen; see
    // StartupPermissionPrompter, triggered from MyApp.

    pushService.onNotificationTap.listen((payload) {
      final deepLink = payload.deepLink;
      if (deepLink != null && deepLink.isNotEmpty) {
        Log.d('Push: navigating to deepLink=$deepLink');
        try {
          _openLink(deepLink);
        } on Object catch (e) {
          Log.e('Push: failed to navigate to $deepLink', error: e);
        }
      }
    });

    Log.d(
      'Push: notification service bootstrapped. token: ${pushService.fcmToken == null ? 'none' : 'present'}',
    );
  } on Object catch (e, stack) {
    // Never crash the app because of push setup — non-critical infrastructure.
    Log.e('Push: initialization failed (non-fatal)', error: e, stackTrace: stack);
  }
}

/// Returns the `onLink` subscription so the caller can cancel it on
/// dispose — previously this subscription was fire-and-forgotten (only
/// ever cleaned up incidentally, when AppLinkHandler.dispose() closes its
/// underlying controller on a DI reset), unlike `_router?.dispose()` which
/// is explicitly cancelled.
Future<StreamSubscription<String>?> _initAppLinks() async {
  try {
    final appLinkHandler = di.get<AppLinkHandler>();
    await appLinkHandler.init();

    return appLinkHandler.onLink.listen((location) {
      Log.d('AppLink: navigating to $location');
      try {
        _openLink(location);
      } on Object catch (e) {
        Log.e('AppLink: failed to navigate to $location', error: e);
      }
    });
  } on Object catch (e, stack) {
    // Never crash the app because of deep link setup — non-critical infrastructure.
    Log.e('AppLink: initialization failed (non-fatal)', error: e, stackTrace: stack);
    return null;
  }
}

/// Best-effort startup sweep of expired offline-cache rows — see
/// [ApiCacheDao.deleteExpired] for why this is needed at all (the
/// per-key opportunistic eviction in [ApiCacheDao.get] only cleans up a row
/// someone actually reads again).
Future<void> _cleanUpExpiredApiCache() async {
  try {
    final cutoff = DateTime.now().subtract(OfflineCacheInterceptor.maxCacheAge);
    final deleted = await di.get<ApiCacheDao>().deleteExpired(cutoff);
    if (deleted > 0) {
      Log.d('AppBootstrap: cleaned up $deleted expired offline-cache row(s)');
    }
  } on Object catch (e, stack) {
    Log.e('AppBootstrap: expired offline-cache cleanup failed (non-fatal)', error: e, stackTrace: stack);
  }
}

Future<void> _initConfigApp() async {
  // Register the concrete SDUI renderer from flutter_base_ui into the core
  // delegate. This allows OtaModuleWrapper (in core) to render complex UI
  // components without creating a circular dependency back to the UI package.
  // Done before anything that can throw, so a failing service further down
  // cannot leave server-driven screens without a renderer.
  SduiWidgetFactoryDelegate.register((node, ctx) => SDUIRenderer(json: node));

  // At the same time: the first screen waits for all of them.
  await Future.wait([
    _initLanguage(),
    _initTheme(),
    // ── Security: Anti-Screenshot & App Switcher Mask (Cross-Platform) ────
    if (!kDebugMode && appExtensions.screenProtection)
      ScreenProtector.setScreenProtection(true),
  ]);
}

Future<void> _initLanguage() async {
  await di.get<LanguageCubit>().getLanguage();
}

Future<void> _initTheme() async {
  await di.get<ThemeCubit>().getTheme();
}

// ── Background callback (top-level, required by native_workmanager) ──────────

/// Top-level function invoked by `native_workmanager` when the OS fires the
/// background task. Runs in a headless Dart isolate.
@pragma('vm:entry-point')
Future<bool> _outboxSyncCallback(Map<String, dynamic>? input) =>
    runFlutterBaseBackgroundSync(input);

/// One background outbox sync, as the OS runs it in a headless isolate.
///
/// An app that sets [AppExtensions.environment], pins or a response envelope
/// calls this from its own top-level entry point with the same extensions,
/// and passes that entry point as [AppExtensions.backgroundSync]:
///
/// ```dart
/// @pragma('vm:entry-point')
/// Future<bool> myBackgroundSync(Map<String, dynamic>? input) =>
///     runFlutterBaseBackgroundSync(input, extensions: myExtensions);
/// ```
Future<bool> runFlutterBaseBackgroundSync(
  Map<String, dynamic>? input, {
  AppExtensions extensions = const AppExtensions(),
}) async {
  WidgetsFlutterBinding.ensureInitialized();
  appExtensions = extensions;
  extensions.applyStaticSettings();

  // Log trees are per-isolate state, so main()'s planting does not carry
  // over here — without this every Log call in this isolate goes nowhere.
  Log.plant(DebugLogTree());
  Log.captureCoreLogs();

  // Integrations (local notifications, crash reporting) set themselves up
  // in this isolate too: main() never ran here.
  await initializeIntegrations(extensions.integrations, (i) => i.initializeInBackground());
  for (final integration in activeIntegrations) {
    for (final tree in integration.logTrees(background: true)) {
      Log.plant(consentGatedTree(integration, PiiRedactingTree(tree)));
    }
  }
  if (extensions.consentMode == ConsentMode.notRequired) {
    await applyConsentToIntegrations(TelemetryConsent.allGranted);
  }

  return runHeadlessOutboxSync(
    // main() never ran in this isolate, so the global environment is unset
    // and setupHeadlessDI() would throw a StateError reading it.
    configureEnvironment: () =>
        environment = (extensions.environment ?? Environment.new)(),
    setupDependencies: () async {
      await setupHeadlessDI();
      // The user's choices apply here too: nothing is reported from the
      // background isolate that they refused in the app.
      await startConsent(di, extensions);
    },
    processOutbox: () => di.get<OutboxSyncWorker>().processOutbox(),
    reportError: (error, stack) async {
      Log.e('BackgroundSyncScheduler: outbox sync failed', error: error, stackTrace: stack);
      if (!kDebugMode) reportToIntegrations(error, stack, fatal: false);
    },
  );
}
