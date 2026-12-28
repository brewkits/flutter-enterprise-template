import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_runtime/app_extensions.dart';
import 'package:flutter_base_runtime/bootstrap/app_bootstrap.dart';
import 'package:flutter_base_runtime/error_screens/error_screens.dart';
import 'package:flutter_base_runtime/integration.dart';
import 'package:core_domain/privacy/telemetry_consent.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter/services.dart' show appFlavor;
import 'package:flutter_base_core/app/core_global.dart';
import 'package:flutter_base_core/constants/environment_validator.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_core/error/ssl_pinning_exception.dart';
import 'package:flutter_base_core/utils/image_cache_manager.dart';
import 'package:flutter_base_core/logger/debug_log_tree.dart';
import 'package:flutter_base_core/logger/pii_redacting_tree.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:flutter_base_core/utils/tti_tracker.dart';
import 'package:flutter_base_core/telemetry/event_loop_watchdog.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:flutter_phoenix/flutter_phoenix.dart';


// Held so it can be stopped (e.g. from tests or a future teardown hook)
// instead of running forever with no reference to cancel it.
final _eventLoopWatchdog = EventLoopWatchdog();

/// Starts the app. An app built on the base calls this from its own `main()`
/// with its [extensions] (extra routes, dependencies and home entries); see
/// `examples/demo_app`.
void runFlutterBase({AppExtensions extensions = const AppExtensions()}) {
  appExtensions = extensions;
  runZonedGuarded(
    () async {
      final widgetsBinding = WidgetsFlutterBinding.ensureInitialized();

      // Planted before the first Log call below. Log dispatches to planted
      // trees only, so anything logged before this point goes nowhere.
      // Integrations plant their crash-reporting trees further down, once
      // they are up.
      Log.plant(DebugLogTree());
      Log.captureCoreLogs();

      // Initialize RUM before anything else so TTI is measured accurately.
      TtiTracker.init();

      // Start Event Loop Watchdog for jank monitoring (debug builds only —
      // see EventLoopWatchdog.start()).
      _eventLoopWatchdog.start();

      ImageCacheManager.configure();
      FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);
      Log.d('main: WidgetsFlutterBinding initialized');

      // Load compile-time environment (flavor, URLs, etc.).
      Log.d('main: configuring environment');
      await _configEnvironment(extensions).timeout(
        const Duration(seconds: 10),
        onTimeout: () => Log.d('main: environment config timed out'),
      );

      try {
        EnvironmentValidator.validate(environment);
        for (final integration in extensions.integrations) {
          integration.validateEnvironment(environment);
        }
        checkFlavorMatchesBuild(environment.flavor, appFlavor);
      } on StateError catch (e) {
        Log.e('main: environment validation failed', error: e);
        _runErrorApp(EnvErrorApp(message: e.message));
        return;
      }
      extensions.applyStaticSettings();
      if (extensions.needsOwnBackgroundSync && extensions.backgroundSync == null) {
        Log.w(
          'main: AppExtensions changes environment, pins, the response '
          'envelope or integrations but has no backgroundSync; the background '
          'outbox sync will run with the base configuration.',
        );
      }

      // ATT and notification permissions are requested once the first screen
      // is visible, not here: see StartupPermissionPrompter.

      // ── Integrations (crash reporting, analytics, push, security) ─────────
      // Each one the app added; one that fails to start is left out of this
      // run and the app goes on without it.
      await initializeIntegrations(extensions.integrations, (i) => i.initialize(environment));
      for (final integration in activeIntegrations) {
        for (final tree in integration.logTrees(background: false)) {
          // Writes only while the user allows the integration's crash
          // reports (see FlutterBaseIntegration.consentPurposes).
          Log.plant(consentGatedTree(integration, PiiRedactingTree(tree)));
        }
      }
      // Without a consent step the integrations may send from the start.
      // Otherwise they wait for the user's stored choices, read once DI is
      // up (AppBootstrap); errors raised before that are held, not sent.
      if (extensions.consentMode == ConsentMode.notRequired) {
        await applyConsentToIntegrations(TelemetryConsent.allGranted);
      }

      PlatformDispatcher.instance.onError = (error, stack) {
        final sslException = _extractSslPinningException(error);
        if (sslException != null) {
          Log.e('SSL Pinning failure: $sslException');
          _runErrorApp(const SslPinningErrorApp());
          return true;
        }
        if (kDebugMode) {
          // Returning true marks the error as handled, so Flutter prints
          // nothing: log it, or async errors vanish during development.
          Log.e('Uncaught platform error', error: error, stackTrace: stack);
        } else {
          // Each integration reports it; one that throws does not stop the
          // others.
          reportToIntegrations(error, stack);
        }
        return true;
      };

      // Phoenix wraps AppBootstrap so that Phoenix.rebirth(context) in the
      // debug menu re-runs DI + router construction without restarting the OS
      // process. One-time setup above (environment, integrations) is
      // intentionally outside Phoenix so it only runs once per process lifetime.
      Log.d('main: running app');
      runApp(Phoenix(child: const AppBootstrap()));
    },
    (error, stack) {
      final sslException = _extractSslPinningException(error);
      if (sslException != null) {
        Log.e('SSL Pinning failure: $sslException');
        _runErrorApp(const SslPinningErrorApp());
        return;
      }
      if (!kDebugMode) {
        reportToIntegrations(error, stack);
      } else {
        Log.e('Uncaught async error', error: error, stackTrace: stack);
      }
    },
  );
}

/// The splash is kept up until the first page of the app; an error screen in
/// its place has to take it down, or the user looks at an empty screen.
void _runErrorApp(Widget app) {
  FlutterNativeSplash.remove();
  runApp(app);
}

Future<void> _configEnvironment(AppExtensions extensions) async {
  environment = await Future.microtask(extensions.environment ?? Environment.new);
  Log.d('Environment loaded: $environment');
}

/// Refuses a build whose native flavor and compiled environment disagree
/// about production: the app takes its flavor from `env=` in the `.env` (or
/// from [AppExtensions.environment]), not from `--flavor`, so a production
/// package built with a dev file would otherwise run as dev against the dev
/// API, with debug tools on. [buildFlavor] is Flutter's `appFlavor` (null
/// when built without `--flavor`).
@visibleForTesting
void checkFlavorMatchesBuild(Flavor flavor, String? buildFlavor) {
  if (buildFlavor == null) return;
  final envIsProduction = flavor == Flavor.production;
  final buildIsProduction = buildFlavor == Flavor.production.name;
  if (envIsProduction != buildIsProduction) {
    throw StateError(
      'This build was made with --flavor $buildFlavor but its environment '
      'says env=${flavor.name}. Build again with the matching .env '
      '(tools/setup_env.sh) or environment.',
    );
  }
}

SslPinningException? _extractSslPinningException(Object error) {
  if (error is SslPinningException) return error;
  if (error is DioException) {
    final inner = error.error;
    if (inner is SslPinningException) return inner;
  }
  return null;
}
