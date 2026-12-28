import 'package:feature_cockpit/feature_cockpit.dart';
import 'package:feature_cockpit/l10n/cockpit_strings.dart' show CockpitLocalizations;
import 'package:feature_kitchen/feature_kitchen.dart';
import 'package:feature_kitchen/l10n/kitchen_strings.dart' show KitchenLocalizations;
import 'package:feature_partner_demo/di/partner_demo_di.module.dart';
import 'package:feature_partner_demo/router/partner_demo_routes.dart';
import 'package:feature_pos/feature_pos.dart';
import 'package:feature_pos/l10n/quay_strings.dart' show QuayLocalizations;
import 'package:flutter/material.dart';
import 'package:flutter_base_local_notifications/flutter_base_local_notifications.dart';
import 'package:flutter_base_runtime/app_extensions.dart';
import 'package:flutter_base_runtime/bootstrap/app_bootstrap.dart' show runFlutterBaseBackgroundSync;
import 'package:flutter_base_core/app/core_global.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_core/infrastructure/analytics/i_analytics_service.dart';
import 'package:core_network_api/i_rest_client.dart';
import 'package:injectable/injectable.dart';

/// The resilience cockpit is for showing the base breaking on purpose, against
/// tools/mock_server. Production builds never get it.
bool get cockpitEnabled => environment.flavor != Flavor.production;

/// The example features added to the base app: their dependencies, routes
/// and home page entries. This is the only place that knows about them; the
/// base app in `apps/flutter_base_app` does not depend on any of them.
final demoExtensions = AppExtensions(
  registerDependencies: (di) async {
    final helper = GetItHelper(di);
    if (cockpitEnabled) await FeatureCockpitPackageModule().init(helper);
    await FeatureKitchenPackageModule().init(helper);
    await FeaturePartnerDemoPackageModule().init(helper);
    await FeaturePosPackageModule().init(helper);
  },
  routes: [
    ...quayRoutes,
    ...kitchenRoutes,
    ...partnerDemoRoutes,
  ],
  // Delivery notices as local notifications (no Firebase needed); a tap
  // opens the shift report, after the login if needed.
  integrations: const [LocalNotificationsIntegration()],
  // Integrations run in the background sync's isolate too, so the demo has
  // its own entry point with these extensions.
  backgroundSync: demoBackgroundSync,
  // Analytics go to the mock server, where the cockpit counts them: the
  // base asks the user first (the consent sheet, Settings → Privacy) and
  // sends nothing until they allow it. The purpose is declared here, before
  // the flavor is known; a production build of the demo registers no
  // analytics, so what the user allows there goes to the base's no-op one.
  extraConsentPurposes: const {ConsentPurpose.analytics},
  overrideDependencies: (di) async {
    if (cockpitEnabled) {
      di.registerLazySingleton<IAnalyticsService>(() => mockServerAnalytics(di.get<IRestClient>()));
    }
  },
  // Each example feature ships its own ARB files (en, vi, ja).
  localizationsDelegates: const [
    QuayLocalizations.delegate,
    KitchenLocalizations.delegate,
    CockpitLocalizations.delegate,
  ],
  appBuilder: (context, child) => cockpitEnabled ? cockpitAppBuilder(context, child) : child!,
  homeShortcuts: [
    HomeShortcut(
      title: (_) => 'Quầy',
      subtitle: (_) => 'Offline POS: outbox, exactly-once payments, OTA menu',
      icon: Icons.storefront,
      color: const Color(0xFFD97706),
      route: quayPath,
    ),
    HomeShortcut(
      title: (_) => 'Bếp',
      subtitle: (_) => 'Live kitchen board: SSE that resumes without loss',
      icon: Icons.soup_kitchen,
      color: const Color(0xFFE11D48),
      route: kitchenPath,
    ),
    HomeShortcut(
      title: (_) => 'Cross-feature navigation',
      subtitle: (_) => 'GoRouter deep links between packages, no event bus',
      icon: Icons.hub,
      route: partnerDemoPath,
    ),
  ],
);

/// The background outbox sync with the demo's extensions (its local
/// notifications), which the background isolate cannot get from
/// [demoExtensions] in the main isolate.
@pragma('vm:entry-point')
Future<bool> demoBackgroundSync(Map<String, dynamic>? input) =>
    runFlutterBaseBackgroundSync(input, extensions: demoExtensions);
