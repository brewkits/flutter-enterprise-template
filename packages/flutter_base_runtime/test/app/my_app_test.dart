import 'package:core_domain/constants/enum/app_theme.dart';
import 'package:core_domain/domain/core_user.dart';
import 'package:core_global_states/common_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_base_core/app/core_global.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/network/session_repository.dart';
import 'package:flutter_base_core/network/token_cache.dart';
import 'package:flutter_base_core/presentation/global_states/authentication_cubit.dart';
import 'package:flutter_base_core/presentation/global_states/language_cubit.dart';
import 'package:flutter_base_core/presentation/global_states/theme_cubit.dart';
import 'package:flutter_base_core/router/app_page_route.dart';
import 'package:flutter_base_core/app/core_context.dart' show rootNavigatorKey;
import 'package:flutter_base_runtime/app/my_app.dart';
import 'package:flutter_base_runtime/app_extensions.dart';
import 'package:flutter_base_runtime/router/app_redirect.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

class _Environment extends Fake implements IEnvironment {
  @override
  String get appName => 'Test App';
  @override
  Flavor get flavor => Flavor.staging;
}

class _CommonRepository extends Mock implements CommonRepository {}

/// MyApp: what the app does when the session changes, and what it builds
/// around every page. The router here is a small stand-in with the same
/// root navigator key; the redirect rules have their own tests.
void main() {
  late AuthenticationCubit auth;
  late LanguageCubit language;
  late GoRouter router;

  setUp(() async {
    environment = _Environment();
    appExtensions = const AppExtensions();
    pendingLocation.clear();
    await di.reset();

    // OfflineBannerWrapper asks connectivity_plus; answer "online".
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (_) async => <String>['wifi'],
    );
    messenger.setMockStreamHandler(
      const EventChannel('dev.fluttercommunity.plus/connectivity_status'),
      MockStreamHandler.inline(onListen: (_, __) {}),
    );

    final common = _CommonRepository();
    when(() => common.setLanguage(any())).thenAnswer((_) async {});
    when(() => common.setTheme(any())).thenAnswer((_) async {});
    auth = AuthenticationCubit(SessionRepository(TokenCache()));
    language = LanguageCubit(common)..setLanguage(Language.english);
    di
      ..registerSingleton<AuthenticationCubit>(auth)
      ..registerSingleton<LanguageCubit>(language)
      ..registerSingleton<ThemeCubit>(ThemeCubit(common));

    Widget page(String name) => Scaffold(body: Text(name));
    router = GoRouter(
      navigatorKey: rootNavigatorKey,
      initialLocation: AppPageRoute.root,
      routes: [
        GoRoute(path: AppPageRoute.root, builder: (_, __) => page('splash')),
        GoRoute(path: AppPageRoute.home, builder: (_, __) => page('home')),
        GoRoute(path: AppPageRoute.login, builder: (_, __) => page('login')),
        GoRoute(path: '/orders/:id', builder: (_, s) => page('order ${s.pathParameters['id']}')),
      ],
    );
  });

  tearDown(() async {
    router.dispose();
    await auth.close();
    await di.reset();
  });

  setUpAll(() {
    registerFallbackValue(Language.english);
    registerFallbackValue(AppTheme.light);
  });

  const alice = CoreUser(id: 1, email: 'alice@example.com', name: 'Alice');

  testWidgets('signing in opens home', (tester) async {
    await tester.pumpWidget(MyApp(router: router));
    await tester.pumpAndSettle();
    expect(find.text('splash'), findsOneWidget);

    auth.setAuthenticated(alice);
    await tester.pumpAndSettle();

    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('signing in opens the link the user opened before, once', (tester) async {
    pendingLocation.park('/orders/7');
    await tester.pumpWidget(MyApp(router: router));
    await tester.pumpAndSettle();

    auth.setAuthenticated(alice);
    await tester.pumpAndSettle();

    expect(find.text('order 7'), findsOneWidget);
    expect(pendingLocation.value, isNull);

    // Opened from nowhere, and still there is a way back.
    expect(router.canPop(), isTrue);
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('order 7'), findsNothing);
    expect(router.routerDelegate.currentConfiguration.uri.path, AppPageRoute.home);
  });

  testWidgets('the language follows LanguageCubit', (tester) async {
    await tester.pumpWidget(MyApp(router: router));
    await tester.pumpAndSettle();
    expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).locale, const Locale('en'));

    language.setLanguage(Language.japanese);
    await tester.pumpAndSettle();

    expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).locale, const Locale('ja'));
  });

  testWidgets("the app's own builder wraps every page", (tester) async {
    appExtensions = AppExtensions(
      appBuilder: (context, child) => Banner(
        message: 'QA',
        location: BannerLocation.topEnd,
        child: child,
      ),
    );

    await tester.pumpWidget(MyApp(router: router));
    await tester.pumpAndSettle();

    expect(find.byType(Banner), findsOneWidget);
    expect(find.text('splash'), findsOneWidget);
  });
}
