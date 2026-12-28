import 'package:core_domain/router/app_page_route.dart';
import 'package:core_network_api/i_rest_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_context.dart' show environment;
import 'package:flutter_base_purchases/flutter_base_purchases.dart';
import 'package:flutter_base_runtime/app_extensions.dart';
import 'package:flutter_base_runtime/bootstrap/app_bootstrap.dart' show runFlutterBaseBackgroundSync;
import 'package:go_router/go_router.dart';
import 'package:news_app/demo_store.dart';
import 'package:news_app/email_code_pages.dart';
import 'package:news_app/news_api.dart';
import 'package:news_app/news_environment.dart';
import 'package:news_app/news_pages.dart';

/// Everything that makes this app a newspaper. Nothing in `packages/` is
/// edited.
final newsExtensions = AppExtensions(
  environment: NewsEnvironment.new,
  theme: (theme, base) => base.copyWith(
    primaryColor: const Color(0xFF1E3A8A),
    primaryHoverColor: const Color(0xFF172554),
  ),

  guestLocation: AppPageRoute.home,
  openRoutes: const ['${AppPageRoute.home}/article/:id', codePath, AppPageRoute.settings],

  homeRoutes: [
    GoRoute(
      path: AppPageRoute.home,
      builder: (_, _) => const HeadlinesPage(),
      routes: [
        GoRoute(
          path: 'article/:id',
          builder: (_, state) => ArticlePage(id: state.pathParameters['id']!),
        ),
      ],
    ),
  ],

  // No password anywhere: its own sign-in, in place of the base's.
  authRoutes: [
    GoRoute(path: AppPageRoute.login, builder: (_, _) => const EmailPage()),
    GoRoute(
      path: codePath,
      builder: (_, state) => CodePage(email: state.uri.queryParameters['email'] ?? ''),
    ),
  ],

  integrations: [
    PurchasesIntegration(
      PurchasesConfig(
        productIds: const ['news_month'],
        termsUrl: 'https://example.com/terms',
        privacyUrl: 'https://example.com/privacy',
        header: (_) => const Text('Every article, for less than a coffee a month.'),
      ),
      // Sells through the mock server. A real app leaves this out and gets
      // the App Store or Google Play.
      store: () => DemoStore(environment.apiUrl),
    ),
  ],
  routes: purchasesRoutes,

  registerDependencies: (di) async => di.registerLazySingleton<NewsApi>(() => NewsApi(di<IRestClient>())),
  backgroundSync: newsBackgroundSync,
);

@pragma('vm:entry-point')
Future<bool> newsBackgroundSync(Map<String, dynamic>? input) =>
    runFlutterBaseBackgroundSync(input, extensions: newsExtensions);
