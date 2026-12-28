import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_base_runtime/integration.dart';
import 'package:flutter_base_runtime/router/app_redirect.dart';
import 'package:flutter_base_core/domain/entities/core_user.dart';
import 'package:flutter_base_core/infrastructure/performance/rum_navigator_observer.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:feature_auth/router/auth_routes.dart' as auth;
import 'package:feature_home/router/home_routes.dart' as home;
import 'package:feature_settings/router/settings_routes.dart'
    deferred as settings;
import 'package:feature_splash/presentation/splash_cubit.dart';
import 'package:feature_splash/presentation/splash_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/app_status_repository.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_core/app/debug_override_screen.dart';
import 'package:flutter_base_core/app/force_update_screen.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/network/ota/module_registry_service.dart';
import 'package:flutter_base_core/router/app_page_route.dart';
import 'package:flutter_base_core/router/i_navigation_service.dart';
import 'package:flutter_base_core/presentation/global_states/authentication_cubit.dart';
import 'package:flutter_base_core/presentation/global_states/authentication_state.dart';
import 'package:flutter_base_ui/components/deferred_widget.dart' show DeferredWidget;
import 'package:flutter_base_ui/sdui/campaign_page.dart';
import 'package:go_router/go_router.dart';
import 'package:injectable/injectable.dart';

/// Bridges a [Stream] (e.g. `AuthenticationCubit.stream`) to [GoRouter] so it
/// can re-evaluate [redirect] whenever the stream emits.
///
/// **Lifecycle safety:** This class is constructed exactly once via
/// [buildRouter] in `main()`. During Flutter hot restart, the entire Dart VM
/// is re-initialized, so there is no risk of orphaned subscriptions. The
/// [late final] pattern prevents accidental re-assignment within the same
/// isolate lifetime.
class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream(Stream<dynamic> stream) {
    _sub = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<dynamic> _sub;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}

/// Builds the application's root [GoRouter].
///
/// Accepts an explicit [authCubit] instead of calling [di.get] inline so that:
///   1. The DI container is not touched at module-import time — tests that
///      import this file won't crash because GetIt hasn't been set up yet.
///   2. The router's dependencies are explicit and mockable in tests.
///
/// Call this once in `main()` (or in your root widget) after DI is ready:
/// ```dart
/// final router = buildAppRouter(di.get<AuthenticationCubit>());
/// ```
///
/// [refreshListenable] wires [AuthenticationCubit] and [AppStatusRepository] to
/// GoRouter so the [redirect] guard is re-evaluated reactively whenever auth
/// state or app status changes — e.g. when the user's session expires, or a
/// [MinVersionChecker] flips the app to [AppStatus.forceUpdate], while they
/// are already on a protected screen. Without this, GoRouter only evaluates
/// [redirect] on explicit navigation events, so a mid-session change would
/// leave the user on the current screen until they navigate somewhere.
///
/// [extraRoutes] are added after the base routes; an app built on the base
/// passes its own pages here (see `AppExtensions`). [homeRoutes] and
/// [authRoutes] take the place of the base's.
///
/// With a [guestLocation] the app is usable without signing in: a start
/// without a session opens it, and the base's sign-in page can be left.
GoRouter buildAppRouter(
  AuthenticationCubit authCubit,
  AppStatusRepository appStatusRepository, {
  List<RouteBase> extraRoutes = const [],
  Set<String> openPaths = const {},
  List<RouteBase>? homeRoutes,
  List<RouteBase>? authRoutes,
  WidgetBuilder? loginFooter,
  String? guestLocation,
}) {
  final open = {...openPaths, ?guestLocation};
  Log.d('GoRouter: building router with AppRouteExtraCodec');
  GoRouter? router;
  router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: AppPageRoute.root,
    debugLogDiagnostics: kDebugMode,
    extraCodec: const AppRouteExtraCodec(),
    observers: [
      RumNavigatorObserver(),
      for (final integration in activeIntegrations) ...integration.navigatorObservers,
    ],

    // Re-run redirect whenever AuthenticationCubit or AppStatusRepository emits.
    refreshListenable: Listenable.merge([
      GoRouterRefreshStream(authCubit.stream),
      GoRouterRefreshStream(appStatusRepository.status),
    ]),

    // ── Force-update guard ───────────────────────────────────────────────────
    // Takes priority over the auth guard below: a forced update blocks the
    // app regardless of authentication state, and must not be overridden by
    // the "authenticated user on a public path → home" rule.
    //
    // ── Auth guard ─────────────────────────────────────────────────────────────
    // Redirect unauthenticated users to login, and authenticated users away from
    // public-only paths (e.g. the login screen itself). Before the splash
    // screen has checked for a stored session, a protected location is parked
    // and the user waits on the splash screen instead (see resolveAppRedirect).
    redirect: (context, state) => resolveAppRedirect(
      appStatus: appStatusRepository.currentStatus,
      isAuthenticated: authCubit.state is AuthenticatedState,
      sessionChecked: authCubit.sessionChecked,
      fullPath: state.fullPath,
      location: state.uri.toString(),
      // The page on screen while this redirect runs; null during the very
      // first redirect, before the router exists.
      currentLocation:
          router?.routerDelegate.currentConfiguration.uri.toString(),
      pending: pendingLocation,
      openPaths: open,
      guestLocation: guestLocation,
    ),

    // ── Routes ──────────────────────────────────────────────────────────────────
    // Core routes are declared inline; feature routes are composed via lists.
    // Each feature team owns their route list — no merge conflicts on this file.
    routes: [
      GoRoute(
        path: AppPageRoute.root,
        pageBuilder: (context, state) {
          Log.d('GoRouter: building SplashPage...');
          return CustomTransitionPage(
            key: state.pageKey,
            child: SplashPage(
              cubit: di.get<SplashCubit>(),
              onSignedOut: () {
                final asked = pendingLocation.take();
                if (asked == null) return router!.go(guestLocation ?? AppPageRoute.login);
                openLink(router!, asked, authCubit, openPaths: open, guestLocation: guestLocation);
              },
            ),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return FadeTransition(opacity: animation, child: child);
                },
          );
        },
      ),

      // Feature routes — spread here; each feature owns its list
      ...authRoutes ??
          auth.authRoutes(
            onContinueAsGuest: guestLocation == null ? null : () => _leaveLogin(router!, guestLocation),
            footer: loginFooter,
          ),
      ...homeRoutes ?? home.homeRoutes,

      // Blocking screen — see MinVersionChecker / the force-update redirect guard above.
      GoRoute(
        path: AppPageRoute.forceUpdate,
        builder: (context, state) => const ForceUpdateScreen(),
      ),

      // Deferred Feature: Settings
      GoRoute(
        path: AppPageRoute.settings,
        builder: (context, state) => DeferredWidget(
          loader: settings.loadLibrary,
          builder: () => settings.SettingsPage(cubit: di.get()),
        ),
      ),

      // Dynamic Campaign route — uses CampaignPage (SDUI container)
      GoRoute(
        path: '/campaign/:name',
        builder: (context, state) => CampaignPage(
          cubit: CampaignCubit(),
          campaignName: state.pathParameters['name']!,
        ),
      ),

      // Federated OTA route — renders any registered module as SDUI JSON.
      // Feature teams can override with a local route via
      // INavigationService.registerFederatedRoute().
      GoRoute(
        path: '/federated/:moduleName',
        builder: (context, state) {
          final moduleName = state.pathParameters['moduleName'] ?? '';
          return Scaffold(
            appBar: AppBar(title: Text(moduleName)),
            body: OtaModuleWrapper(
              moduleName: moduleName,
              registry: di.get<IModuleRegistryService>(),
            ),
          );
        },
      ),

      ...extraRoutes,

      // Debug-only route: hidden 5-tap secret menu on SplashPage.
      // Registered for all flavors except production so QA can switch API URLs.
      if (environment.flavor != Flavor.production)
        GoRoute(
          path: DebugOverrideScreen.routeName,
          builder: (_, __) => const DebugOverrideScreen(),
        ),
    ],
  );
  if (homeRoutes != null) _checkDeclares(router, AppPageRoute.home, 'homeRoutes');
  if (authRoutes != null) _checkDeclares(router, AppPageRoute.login, 'authRoutes');
  if (guestLocation != null) {
    _checkDeclares(router, guestLocation, 'guestLocation');
    _forgetPageWhenLoginIsLeft(router, authCubit);
  }
  return router;
}

/// The base navigates to [path] itself, so replaced routes must still have it.
void _checkDeclares(GoRouter router, String path, String setting) {
  if (router.configuration.findMatch(Uri.parse(path)).fullPath != path) {
    throw StateError('AppExtensions.$setting: no route has the path $path');
  }
}

/// Back to the page the guest came from, or to the guest's first page.
void _leaveLogin(GoRouter router, String guestLocation) =>
    router.canPop() ? router.pop() : router.go(guestLocation);

/// A guest who asked for a protected page and then left the sign-in page, by
/// any way out, no longer wants it: signing in tomorrow must not open the
/// checkout of today.
void _forgetPageWhenLoginIsLeft(GoRouter router, AuthenticationCubit authCubit) {
  var wasOnLogin = false;
  router.routerDelegate.addListener(() {
    final onLogin = routePatterns(router).contains(AppPageRoute.login);
    if (wasOnLogin && !onLogin && authCubit.state is! AuthenticatedState) pendingLocation.clear();
    wasOnLogin = onLogin;
  });
}

/// Opens [location] for somebody who does not come from another page of the
/// app: from a link, a notification, or the start.
void openLink(
  GoRouter router,
  String location,
  AuthenticationCubit authCubit, {
  required Set<String> openPaths,
  String? guestLocation,
}) {
  if (authCubit.state is AuthenticatedState) return openWithWayBack(router, location);
  final isOpen = openPaths.contains(router.configuration.findMatch(Uri.parse(location)).fullPath);
  // The redirect keeps the page: until the session is known, or until this
  // person has signed in.
  if (!isOpen || !authCubit.sessionChecked) return router.go(location);
  openWithWayBack(router, location, under: guestLocation ?? AppPageRoute.login);
}

/// Opens [location] with [under] below it when it is a page that stands on
/// its own: there would be no way back from it otherwise.
void openWithWayBack(GoRouter router, String location, {String under = AppPageRoute.home, Object? extra}) {
  final target = router.configuration.findMatch(Uri.parse(location));
  final standsAlone =
      target.matches.length == 1 &&
      target.matches.single is! ShellRouteMatch &&
      target.fullPath != under &&
      target.fullPath != AppPageRoute.home &&
      !AppPageRoute.pathsToIgnoreCheckLogin.contains(target.fullPath);
  if (!standsAlone) return router.go(location);

  // Going to where the router is already tells no listener.
  if (listEquals(routePatterns(router), [under])) {
    unawaited(router.push<void>(location));
    return;
  }

  // Pushed once [under] is there: a push goes on top of the pages of that
  // moment.
  void push() {
    router.routerDelegate.removeListener(push);
    // Elsewhere when a redirect said otherwise, such as a forced update.
    if (router.routerDelegate.currentConfiguration.fullPath != under) return;
    scheduleMicrotask(() => unawaited(router.push<void>(location)));
  }

  router.routerDelegate.addListener(push);
  router.go(under, extra: extra);
}

/// The patterns of every page on the stack, the visible one last, pages that
/// were pushed included.
List<String> routePatterns(GoRouter router) {
  // A page pushed from a tab sits inside that tab's shell.
  Iterable<String> pushed(List<RouteMatchBase> matches) sync* {
    for (final match in matches) {
      if (match is ImperativeRouteMatch) yield match.matches.fullPath;
      if (match is ShellRouteMatch) yield* pushed(match.matches);
    }
  }

  final stack = router.routerDelegate.currentConfiguration;
  return [stack.fullPath, ...pushed(stack.matches)];
}

/// Convenience navigation helpers wrapping GoRouter.
class Navigation {
  Navigation._();

  /// Navigate to [location], replacing the entire back stack.
  static void goToPage(String location, {Object? extra}) {
    rootNavigatorKey.currentContext?.go(location, extra: extra);
  }
}

/// Implementation of [INavigationService] using GoRouter.
@LazySingleton(as: INavigationService)
class AppNavigationService implements INavigationService {
  final _federatedRoutes = <String, String>{};

  @override
  void goTo(String location, {Object? extra}) {
    rootNavigatorKey.currentState?.context.go(location, extra: extra);
  }

  @override
  Future<T?>? push<T extends Object?>(String location, {Object? extra}) {
    return rootNavigatorKey.currentState?.context.push<T>(
      location,
      extra: extra,
    );
  }

  @override
  void pushReplacement(String location, {Object? extra}) {
    rootNavigatorKey.currentState?.context.pushReplacement(
      location,
      extra: extra,
    );
  }

  @override
  void pop<T extends Object?>([T? result]) {
    rootNavigatorKey.currentState?.context.pop(result);
  }

  @override
  void registerFederatedRoute(String moduleName, String localPath) {
    _federatedRoutes[moduleName] = localPath;
  }

  @override
  void navigateFederated(String moduleName) {
    final localPath = _federatedRoutes[moduleName];
    if (localPath != null) {
      goTo(localPath);
    } else {
      push<void>('/federated/$moduleName');
    }
  }
}

/// JSON codec for GoRouter 'extra' parameters.
///
/// Ensures that complex objects passed between routes can be serialized/deserialized
/// for deep linking and state restoration.
class AppRouteExtraCodec extends Codec<Object?, Object?> {
  const AppRouteExtraCodec();

  @override
  Converter<Object?, Object?> get decoder => const _AppRouteExtraDecoder();

  @override
  Converter<Object?, Object?> get encoder => const _AppRouteExtraEncoder();
}

class _AppRouteExtraDecoder extends Converter<Object?, Object?> {
  const _AppRouteExtraDecoder();

  @override
  Object? convert(Object? input) {
    if (input == null) return null;
    if (input is Map<String, dynamic>) {
      final type = input[r'$type'] as String?;
      switch (type) {
        case 'CoreUser':
          return CoreUser.fromJson(input);
      }
    }
    return input;
  }
}

class _AppRouteExtraEncoder extends Converter<Object?, Object?> {
  const _AppRouteExtraEncoder();

  @override
  Object? convert(Object? input) {
    if (input == null) return null;
    if (input is CoreUser) {
      return Map<String, dynamic>.from(input.toJson())..[r'$type'] = 'CoreUser';
    }
    return input;
  }
}
