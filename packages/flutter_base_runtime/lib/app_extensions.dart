import 'package:core_domain/constants/enum/api_code.dart';
import 'package:core_domain/constants/enum/language.dart';
import 'package:core_domain/privacy/telemetry_consent.dart';
import 'package:core_global_states/language_cubit.dart';
import 'package:core_network_api/base_remote_data_source.dart';
import 'package:core_network_api/response_envelope.dart';
import 'package:core_domain/storage/storage_key.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:feature_home/presentation/home_shortcut.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_core/error/error_text.dart' show appErrorText;
import 'package:flutter_base_core/infrastructure/analytics/i_analytics_service.dart';
import 'package:flutter_base_core/network/interceptor/hmac_interceptor.dart';
import 'package:flutter_base_core/presentation/sdui/sdui_link_policy.dart';
import 'package:flutter_base_runtime/integration.dart';
import 'package:flutter_base_runtime/privacy/consent_gated_analytics_service.dart';
import 'package:flutter_base_ui/components/app_logo.dart';
import 'package:flutter_base_ui/theme/app_theme_data.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

export 'package:core_domain/constants/enum/api_code.dart' show ApiCode;
export 'package:core_domain/constants/enum/language.dart' show Language;
export 'package:core_domain/storage/storage_key.dart' show StorageKey;
export 'package:feature_home/presentation/home_shortcut.dart' show HomeShortcut;
export 'package:core_domain/privacy/telemetry_consent.dart' show ConsentMode, ConsentPurpose;
export 'package:flutter_base_runtime/integration.dart' show FlutterBaseIntegration;

/// What an app built on the base adds to it or changes in it, without
/// editing the base.
///
/// Pass it to `runFlutterBase` (in `main.dart`). The base app itself passes
/// none. `examples/demo_app` uses it to add the demo features, and
/// `examples/blank_app` shows the settings that replace parts of the base
/// (its own environment, theme, strings, services, response shape, pins):
///
/// ```dart
/// void main() => runFlutterBase(
///   extensions: AppExtensions(
///     registerDependencies: (di) => MyFeaturePackageModule().init(GetItHelper(di)),
///     routes: myFeatureRoutes,
///     homeShortcuts: [HomeShortcut(...)],
///   ),
/// );
/// ```
class AppExtensions {
  const AppExtensions({
    this.registerDependencies,
    this.routes = const [],
    this.homeShortcuts = const [],
    this.homeRoutes,
    this.authRoutes,
    this.loginFooter,
    this.guestLocation,
    this.appBuilder,
    this.environment,
    this.theme,
    this.logo,
    this.localizationsDelegates = const [],
    this.languages = Language.values,
    this.openRoutes = const [],
    this.overrideDependencies,
    this.pinnedCertificates = const [],
    this.sduiAllowedHosts,
    this.storageKeys = const [],
    this.errorText,
    this.responseEnvelope,
    this.backgroundSync,
    this.integrations = const [],
    this.consentMode = ConsentMode.askFirst,
    this.extraConsentPurposes = const {},
    this.appKeySigning = true,
    this.requestsTracking = false,
    this.screenProtection = true,
  });

  /// Registers the extra features' dependencies. Runs after the base DI is
  /// ready, on every (re)start of the app, including a Phoenix rebirth.
  final Future<void> Function(GetIt di)? registerDependencies;

  /// Routes added after the base routes.
  final List<RouteBase> routes;

  /// Entries added to the base's home page, in order.
  final List<HomeShortcut> homeShortcuts;

  /// The app's own home, in place of the base's. One of the routes must have
  /// the path `AppPageRoute.home`, where the base goes after a sign-in. For
  /// tabs, a `StatefulShellRoute` whose first branch has it.
  final List<RouteBase>? homeRoutes;

  /// The app's own sign-in, in place of the base's (a phone number and a
  /// code, single sign-on...). One of the routes must have the path
  /// `AppPageRoute.login`; list the others in [openRoutes], and `push` them.
  /// `ISessionStarter` signs the user in with what the backend answered.
  final List<RouteBase>? authRoutes;

  /// Shown under the base's sign-in form: the way to the app's own sign-up
  /// or password pages. Those are [routes], listed in [openRoutes].
  final WidgetBuilder? loginFooter;

  /// Where the app opens for somebody who has not signed in, for example
  /// `AppPageRoute.home` or a catalogue. Null (the default) opens the
  /// sign-in page. The path of a route without parameters; it counts as one
  /// of the [openRoutes].
  ///
  /// Pages not in [openRoutes] still ask to sign in, and open afterwards.
  /// Signing out leads back here. An open page is also shown after that, so
  /// it must follow `AuthenticationCubit` for anything personal.
  final String? guestLocation;

  /// Wraps every page of the app, inside the router's navigator, theme and
  /// localizations, around the base app's own wrappers. For an overlay that
  /// is on every screen, such as a developer panel in non-production builds.
  /// Gets the router's [Navigator], so it can push routes.
  final TransitionBuilder? appBuilder;

  /// The app's own configuration (API URL, keys, flavor, app name). Without
  /// it the base reads the `.env` compiled into flutter_base_core. Each app
  /// in the workspace can then talk to its own backend.
  ///
  /// The background sync runs in another isolate and cannot see this; pass
  /// [backgroundSync] too (see `runFlutterBaseBackgroundSync`).
  final IEnvironment Function()? environment;

  /// The app's brand. Gets the base tokens for the light or dark theme and
  /// returns the ones to use, usually `base.copyWith(primaryColor: ...)`.
  final AppThemeData Function(AppTheme theme, AppThemeData base)? theme;

  /// The logo on the splash and sign-in pages, in place of the base's, for
  /// example `(_) => Image.asset('assets/logo.png')`.
  final WidgetBuilder? logo;

  /// The app's own localizations, placed before the base's, so an app string
  /// wins over a base string of the same key.
  final List<LocalizationsDelegate<dynamic>> localizationsDelegates;

  /// The languages the user can choose, in the picker's order. The base's
  /// three unless set. For one the base has no strings in, its screens are in
  /// English until [localizationsDelegates] holds a delegate that supports
  /// that language for the base's `AppLocalizations`.
  ///
  /// ```dart
  /// languages: [...Language.values, Language(code: 'ar', name: 'العربية')],
  /// ```
  final List<Language> languages;

  /// Route patterns (as declared on `GoRoute.path`) that open whether or not
  /// the user is signed in, such as onboarding or a public catalogue. Every
  /// other route still requires a session.
  final List<String> openRoutes;

  /// Replaces services the base registered (analytics, crash reporting,
  /// storage...). Runs right after the base registrations, before anything
  /// resolves them, with re-registration allowed:
  ///
  /// ```dart
  /// overrideDependencies: (di) async =>
  ///     di.registerLazySingleton<IAnalyticsService>(MyAnalytics.new),
  /// ```
  final Future<void> Function(GetIt di)? overrideDependencies;

  /// SHA-256 certificate fingerprints pinned in production, added to
  /// `SslConfig.allowedFingerprints`, so an app pins its own API without
  /// editing core.
  final List<String> pinnedCertificates;

  /// Hosts a server-driven screen may open. None unless set.
  final List<String>? sduiAllowedHosts;

  /// Every `StorageKey.app` this app writes to `LocalStorage`: what is not
  /// marked as kept is cleared when a session ends. Writing one that is not
  /// listed here throws.
  final List<StorageKey> storageKeys;

  /// The app's words for its backend's error codes, or for one of the
  /// base's. Null leaves a code to the base.
  ///
  /// ```dart
  /// errorText: (code, locale) =>
  ///     code == soldOut ? lookupMyLocalizations(locale).soldOut : null,
  /// ```
  final String? Function(ApiCode code, Locale locale)? errorText;

  /// How the app's backend wraps responses. Null keeps the base's
  /// `{data, error}` shape; `PlainEnvelope` reads plain REST bodies.
  final ResponseEnvelope? responseEnvelope;

  /// The app's own top-level background entry point, for an app that sets
  /// [environment], [pinnedCertificates],
  /// [responseEnvelope], [storageKeys] or [integrations]. It must be a
  /// top-level function marked `@pragma('vm:entry-point')` that calls
  /// `runFlutterBaseBackgroundSync(input, extensions: <the same extensions>)`.
  /// Null runs the base's own, which knows none of the app's settings.
  final Future<bool> Function(Map<String, dynamic>? input)? backgroundSync;

  /// Optional services plugged into the base (crash reporting, analytics,
  /// push, device security), in order. The base adds none: see
  /// `flutter_base_firebase`, `flutter_base_sentry` and
  /// `flutter_base_security`.
  final List<FlutterBaseIntegration> integrations;

  /// Whether the user is asked before analytics and crash reports are sent.
  /// [ConsentMode.askFirst] (the default) asks once after the first screen
  /// and sends nothing for a purpose until it is allowed; the Settings page
  /// lets the user change it. [ConsentMode.notRequired] sends without
  /// asking. See doc/guides/privacy_consent.md.
  final ConsentMode consentMode;

  /// Purposes the app's own services use, on top of its [integrations]'
  /// (for example `{ConsentPurpose.analytics}` for an analytics service set
  /// in [overrideDependencies]), so the user is asked for them too.
  final Set<ConsentPurpose> extraConsentPurposes;

  /// Whether requests without a session signing key are signed with the
  /// app key (HMAC v1). Set it to false once the backend issues session keys
  /// to every client and refuses v1: those requests (login, token refresh)
  /// then go unsigned, and the key compiled into the app is used for
  /// nothing. See doc/architecture/hmac_session_keys.md.
  final bool appKeySigning;

  /// Whether the app asks for App Tracking Transparency on iOS at start-up
  /// (after the consent sheet, and not after a "no" to analytics).
  ///
  /// Off by default: Apple wants the prompt only from apps that track, and
  /// iOS terminates an app that asks without `NSUserTrackingUsageDescription`
  /// in its Info.plist. An app that tracks (for example with Firebase
  /// Analytics' advertising id) sets it and adds that key.
  final bool requestsTracking;

  /// Whether release and profile builds block screenshots and screen
  /// recording on every page. On by default, as banking apps need. An app
  /// whose users share screens turns it off, and can still protect single
  /// pages with `ScreenProtector.setScreenProtection`.
  final bool screenProtection;

  /// Every purpose the user is asked about: the active integrations' and
  /// [extraConsentPurposes].
  Set<ConsentPurpose> get consentPurposes => {
    ...extraConsentPurposes,
    for (final integration in activeIntegrations) ...integration.consentPurposes,
  };

  /// Whether this app changes the configuration the background isolate needs.
  bool get needsOwnBackgroundSync =>
      !appKeySigning ||
      environment != null ||
      pinnedCertificates.isNotEmpty ||
      responseEnvelope != null ||
      storageKeys.any((key) => !key.keptAfterSignOut) ||
      integrations.isNotEmpty;

  /// Applies the settings that live in static configuration of the base
  /// ([responseEnvelope], [sduiAllowedHosts], [storageKeys], [logo]...). Runs before DI, in the app
  /// and in the background isolate.
  void applyStaticSettings() {
    HmacInterceptor.appKeySigning = appKeySigning;
    AppLogo.builder = logo;
    LocalStorage.appKeys = List.unmodifiable(storageKeys);
    final text = errorText;
    // The language the user chose: the base's own strings are in English for
    // one it has no translation in.
    appErrorText = text == null
        ? null
        : (code, locale) {
            final di = GetIt.instance;
            return text(code, di.isRegistered<LanguageCubit>() ? Locale(di<LanguageCubit>().state.code) : locale);
          };
    Language.supported = List.unmodifiable(languages);
    final envelope = responseEnvelope;
    if (envelope != null) BaseRemoteDataSource.defaultEnvelope = envelope;
    final hosts = sduiAllowedHosts;
    if (hosts != null) SduiLinkPolicy.allowedHosts = List.unmodifiable(hosts);
  }

  /// Runs the active integrations' `registerDependencies`, then
  /// [overrideDependencies], on [di] with re-registration allowed for this
  /// call only (GetIt otherwise refuses a second registration).
  ///
  /// When the app sends analytics, the `IAnalyticsService` that ends up
  /// registered is then wrapped in [ConsentGatedAnalyticsService].
  Future<void> applyOverridesTo(GetIt di) async {
    final override = overrideDependencies;
    if (override == null && activeIntegrations.isEmpty && extraConsentPurposes.isEmpty) return;
    final before = di.allowReassignment;
    di.allowReassignment = true;
    try {
      await forEachIntegration('registerDependencies', (i) => i.registerDependencies(di));
      await override?.call(di);
      if (consentPurposes.contains(ConsentPurpose.analytics) && di.isRegistered<IAnalyticsService>()) {
        final inner = di.get<IAnalyticsService>();
        di.registerLazySingleton<IAnalyticsService>(() => ConsentGatedAnalyticsService(inner));
      }
    } finally {
      di.allowReassignment = before;
    }
  }

  /// Runs [registerDependencies] and registers [homeShortcuts].
  Future<void> applyTo(GetIt di) async {
    await registerDependencies?.call(di);
    if (homeShortcuts.isNotEmpty) {
      di.registerSingleton<HomeShortcuts>(HomeShortcuts(homeShortcuts));
    }
  }
}

/// The extensions passed to `runFlutterBase`; kept for Phoenix rebirths,
/// which rebuild the app from scratch.
AppExtensions appExtensions = const AppExtensions();
