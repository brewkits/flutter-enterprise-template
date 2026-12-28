import 'package:blank_app/blank_environment.dart';
import 'package:blank_app/blank_strings.dart';
import 'package:core_network_api/response_envelope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_runtime/app_extensions.dart';
import 'package:flutter_base_runtime/bootstrap/app_bootstrap.dart' show runFlutterBaseBackgroundSync;
import 'package:flutter_base_core/infrastructure/analytics/i_analytics_service.dart';
import 'package:go_router/go_router.dart';

const welcomePath = '/welcome';
const cataloguePath = '/catalogue';

/// Everything this app changes in the base. Nothing in `apps/` or
/// `packages/` is edited for it.
final blankExtensions = AppExtensions(
  environment: BlankEnvironment.new,
  // A plain REST backend: bodies are the data, errors carry code/message.
  responseEnvelope: const PlainEnvelope(),
  theme: (theme, base) => base.copyWith(primaryColor: const Color(0xFF0F766E)),
  localizationsDelegates: const [BlankStrings.delegate],
  openRoutes: const [welcomePath],
  overrideDependencies: (di) async => di.registerLazySingleton<IAnalyticsService>(LogOnlyAnalytics.new),
  sduiAllowedHosts: const ['example.com'],
  routes: [
    GoRoute(path: welcomePath, builder: (context, state) => const WelcomePage()),
    GoRoute(path: cataloguePath, builder: (context, state) => const Scaffold(body: Center(child: Text('Catalogue')))),
  ],
  homeShortcuts: [
    HomeShortcut(
      title: (context) => BlankStrings.of(context).shortcutTitle,
      subtitle: (_) => 'Added by the app',
      icon: Icons.storefront,
      route: cataloguePath,
    ),
  ],
  backgroundSync: blankBackgroundSync,
);

/// The background outbox sync with this app's settings (environment,
/// envelope), which the background isolate cannot get from [blankExtensions]
/// in the main isolate.
@pragma('vm:entry-point')
Future<bool> blankBackgroundSync(Map<String, dynamic>? input) =>
    runFlutterBaseBackgroundSync(input, extensions: blankExtensions);

/// Replaces the base's Firebase analytics: this app sends no analytics.
class LogOnlyAnalytics implements IAnalyticsService {
  final events = <String>[];

  @override
  Future<void> logEvent({required String name, Map<String, Object>? parameters}) async => events.add(name);

  @override
  Future<void> setCurrentScreen({required String screenName, String? screenClassOverride}) async {}

  @override
  Future<void> setUserId(String? id) async {}
}

/// A public page: it opens before sign-in (see [AppExtensions.openRoutes]).
class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = BlankStrings.of(context);
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(strings.welcomeTitle, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 8),
              Text(strings.welcomeBody),
            ],
          ),
        ),
      ),
    );
  }
}
