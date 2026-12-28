import 'dart:async' show StreamSubscription, unawaited;

import 'package:flutter/material.dart';
import 'package:flutter_base_runtime/app_extensions.dart';
import 'package:flutter_base_runtime/l10n/app_localizations.dart';
import 'package:flutter_base_runtime/l10n/english_fallback.dart';
import 'package:flutter_base_core/l10n/localizations.dart' as core_l10n;
import 'package:flutter_base_runtime/bootstrap/startup_permissions.dart';
import 'package:flutter_base_runtime/router/app_router.dart';
import 'package:flutter_base_runtime/router/app_redirect.dart';
import 'package:flutter_base_core/app/app_global_define.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/presentation/global_states/authentication_cubit.dart';
import 'package:flutter_base_core/presentation/global_states/authentication_state.dart';
import 'package:flutter_base_core/presentation/global_states/language_cubit.dart';
import 'package:flutter_base_core/presentation/global_states/theme_cubit.dart';
import 'package:flutter_base_core/router/app_page_route.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:flutter_base_core/utils/tti_tracker.dart';
import 'package:flutter_base_ui/theme/app_theme_data.dart';
import 'package:flutter_base_ui/components/offline_banner_wrapper.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:go_router/go_router.dart';

/// Root application widget.
///
/// [StatefulWidget] rather than [StatelessWidget] so that [router] (which
/// contains [GoRouterRefreshStream]) is disposed when the widget is removed
/// from the tree.  As a [StatelessWidget], the router's [StreamSubscription]
/// to [AuthenticationCubit] would never be cancelled for the process lifetime
/// — acceptable but avoids the "stream never closed" lint warning and keeps
/// memory profilers clean.
class MyApp extends StatefulWidget {
  /// [router] must be created after DI setup is complete (in `main()`) and
  /// passed in — never constructed inside the widget tree.  Constructing it
  /// inside `build()` would recreate the router on every rebuild and reset
  /// the navigation stack.
  const MyApp({required this.router, super.key});

  final GoRouter router;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  bool _wasSignedIn = false;

  @override
  void initState() {
    super.initState();
    widget.router.routerDelegate.addListener(_onRouteChanged);
  }

  @override
  void dispose() {
    widget.router.routerDelegate.removeListener(_onRouteChanged);
    super.dispose();
  }

  /// Leaving the splash route (to login, home, or a deep-linked page) means a
  /// real screen is about to show: record how long the start took, and ask for
  /// permissions once it is drawn.
  /// Runs once per process (see StartupPermissionPrompter).
  void _onRouteChanged() {
    final path = widget.router.routerDelegate.currentConfiguration.uri.path;
    if (path.isEmpty || path == AppPageRoute.root) return;
    widget.router.routerDelegate.removeListener(_onRouteChanged);
    // The first screen the user can act on, whichever it is. The route's
    // pattern, not the location: that may hold an id.
    final screen = widget.router.routerDelegate.currentConfiguration.fullPath;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(TtiTracker.markInteractive(screen)),
    );
    requestStartupPermissionsAfterFrame();
  }

  /// After a session ended: a guest starts over at the guest's first page.
  /// Without guests, a protected page still on screen (pushed on top of an
  /// open one) makes way for the sign-in page.
  void _leaveSignedInPages() {
    if (!mounted || di.get<AuthenticationCubit>().state is AuthenticatedState) return;
    final guestLocation = appExtensions.guestLocation;
    if (guestLocation != null) {
      if (!routePatterns(widget.router).contains(AppPageRoute.login)) widget.router.go(guestLocation);
      return;
    }
    final open = {...AppPageRoute.pathsToIgnoreCheckLogin, ...appExtensions.openRoutes};
    if (!routePatterns(widget.router).every(open.contains)) widget.router.go(AppPageRoute.login);
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: di.get<AuthenticationCubit>()),
        BlocProvider.value(value: di.get<LanguageCubit>()),
        BlocProvider.value(value: di.get<ThemeCubit>()),
      ],
      child: MultiBlocListener(
        listeners: [
          BlocListener<AuthenticationCubit, AuthenticationState>(
            listener: (context, state) {
              // Remove the native splash on the FIRST auth state change (login
              // success or session restore). Calling remove() on subsequent
              // state changes is a no-op (FlutterNativeSplash is idempotent).
              FlutterNativeSplash.remove();

              switch (state) {
                case UnAuthenticationState():
                  Log.setUserId(null);
                  // The router's redirect leaves a protected page by itself,
                  // but looks only at the page underneath the pushed ones.
                  if (_wasSignedIn) {
                    WidgetsBinding.instance.addPostFrameCallback((_) => _leaveSignedInPages());
                  }
                  _wasSignedIn = false;
                case final AuthenticatedState authenticated:
                  Log.setUserId(authenticated.user.id.toString());
                  _wasSignedIn = true;
                  // GoRouter redirect does NOT push to home on authentication
                  // (it only redirects away from protected paths when unauthed).
                  // Explicit navigation here is still required for the login →
                  // home transition and for session-restore on app start.
                  //
                  // [FIX BUG]: Wrap in addPostFrameCallback to avoid "Duplicate
                  // navigation" or build-phase navigation errors.
                  //
                  // A location parked by the router during a cold start (deep
                  // link or notification tap opened before the session was
                  // checked) wins over home, and is used only once.
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!context.mounted) return;
                    final parked = pendingLocation.take();
                    if (parked != null) {
                      openWithWayBack(widget.router, parked, extra: authenticated.user);
                      return;
                    }
                    Navigation.goToPage(
                      AppPageRoute.home,
                      extra: authenticated.user,
                    );
                  });
              }
            },
          ),
        ],
        child: _AppView(router: widget.router),
      ),
    );
  }
}

/// Separated from [MyApp] so that theme and language changes only rebuild
/// [_AppView] — not the [MultiBlocProvider] / [MultiBlocListener] layer above
/// it.  Using [context.watch] instead of nested [BlocBuilder]s also avoids the
/// double-rebuild that occurred when both cubits emitted in the same frame.
class _AppView extends StatelessWidget {
  const _AppView({required this.router});

  final GoRouter router;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LanguageCubit, Language>(
      builder: (context, languageState) {
        return BlocBuilder<ThemeCubit, AppTheme>(
          builder: (context, appTheme) {
            final baseTheme = appTheme.toAppThemeData();
            final themeData =
                appExtensions.theme?.call(appTheme, baseTheme) ?? baseTheme;

            Log.d(
              '_AppView: building with language=${languageState.code}, theme=${appTheme.name}',
            );

            // One ThemeData for the whole app, built from the design tokens.
            final theme = themeData.toThemeData();

            return MaterialApp.router(
              title: environment.appName,
              theme: theme,
              routerConfig: router,
              debugShowCheckedModeBanner: false,
              localizationsDelegates: [
                ...appExtensions.localizationsDelegates,
                const EnglishFallback(core_l10n.AppLocalizations.delegate),
                const EnglishFallback(AppShellLocalizations.delegate),
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: [for (final language in Language.supported) Locale(language.code)],
              locale: Locale(languageState.code),
              builder: (context, child) {
                final page = OfflineBannerWrapper(child: child!);
                final extra = appExtensions.appBuilder;
                return extra == null ? page : extra(context, page);
              },
            );
          },
        );
      },
    );
  }
}
