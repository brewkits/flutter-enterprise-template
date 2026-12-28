import 'package:flutter_base_ui/components/app_logo.dart';
import 'package:core_error/error_message.dart';
import 'package:core_network_api/core_network_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/error/error_text.dart';
import 'package:flutter_base_core/l10n/localizations.dart';
import 'package:flutter_base_runtime/app_extensions.dart';
import 'package:flutter_base_runtime/error_screens/error_screens.dart';
import 'package:flutter_base_runtime/run_flutter_base.dart' show checkFlavorMatchesBuild;
import 'package:flutter_base_runtime/router/app_redirect.dart';
import 'package:flutter_base_core/app/app_status_repository.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_core/network/pinning_store.dart';
import 'package:flutter_base_core/presentation/sdui/sdui_link_policy.dart';
import 'package:flutter_base_core/router/app_page_route.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

abstract class _Analytics {
  String get name;
}

class _BaseAnalytics implements _Analytics {
  @override
  String get name => 'base';
}

class _AppAnalytics implements _Analytics {
  @override
  String get name => 'app';
}

void main() {
  group('openRoutes', () {
    String? redirect({required bool signedIn, required String path}) => resolveAppRedirect(
      appStatus: AppStatus.normal,
      isAuthenticated: signedIn,
      sessionChecked: true,
      fullPath: path,
      location: path,
      openPaths: const {'/welcome'},
    );

    test('an open route opens when signed out', () {
      expect(redirect(signedIn: false, path: '/welcome'), isNull);
    });

    test('an open route opens when signed in, with no bounce to home', () {
      expect(redirect(signedIn: true, path: '/welcome'), isNull);
    });

    test('other routes still need a session', () {
      expect(redirect(signedIn: false, path: '/orders'), AppPageRoute.login);
    });

    test('force update still wins over an open route', () {
      expect(
        resolveAppRedirect(
          appStatus: AppStatus.forceUpdate,
          isAuthenticated: false,
          sessionChecked: true,
          fullPath: '/welcome',
          location: '/welcome',
          openPaths: const {'/welcome'},
        ),
        AppPageRoute.forceUpdate,
      );
    });
  });

  group('overrideDependencies', () {
    test('replaces a base registration', () async {
      final di = GetIt.asNewInstance()..registerLazySingleton<_Analytics>(_BaseAnalytics.new);
      final extensions = AppExtensions(
        overrideDependencies: (di) async => di.registerLazySingleton<_Analytics>(_AppAnalytics.new),
      );

      await extensions.applyOverridesTo(di);

      expect(di.get<_Analytics>().name, 'app');
      expect(di.allowReassignment, isFalse, reason: 'reassignment is allowed for the call only');
    });

    test('without it GetIt still refuses a second registration', () async {
      final di = GetIt.asNewInstance()..registerLazySingleton<_Analytics>(_BaseAnalytics.new);
      await const AppExtensions().applyOverridesTo(di);
      expect(() => di.registerLazySingleton<_Analytics>(_AppAnalytics.new), throwsA(anything));
    });
  });

  group('applyStaticSettings', () {
    testWidgets('shows the logo of the app, and that of the base without one', (tester) async {
      addTearDown(() => AppLogo.builder = null);
      AppExtensions(logo: (_) => const Text('Acme')).applyStaticSettings();
      await tester.pumpWidget(const MaterialApp(home: AppLogo(width: 100)));
      expect(find.text('Acme'), findsOneWidget);
      const AppExtensions().applyStaticSettings();
      await tester.pumpWidget(const MaterialApp(home: AppLogo(width: 101)));
      expect(find.byType(Image), findsOneWidget);
    });

    tearDown(() {
      BaseRemoteDataSource.defaultEnvelope = const DataErrorEnvelope();
      SduiLinkPolicy.allowedHosts = const [];
      const AppExtensions().applyStaticSettings();
    });

    test('sets the response envelope and SDUI hosts', () {
      const AppExtensions(
        responseEnvelope: PlainEnvelope(),
        sduiAllowedHosts: ['shop.example.com'],
      ).applyStaticSettings();

      expect(BaseRemoteDataSource.defaultEnvelope, isA<PlainEnvelope>());
      expect(SduiLinkPolicy.allowsUrl('https://shop.example.com/x'), isTrue);
      expect(SduiLinkPolicy.allowsUrl('https://example.com/x'), isFalse);
    });

    test('leaves the base defaults when unset', () {
      const AppExtensions().applyStaticSettings();
      expect(BaseRemoteDataSource.defaultEnvelope, isA<DataErrorEnvelope>());
      expect(SduiLinkPolicy.allowedHosts, isEmpty);
    });

    test("an app's words for an error code, its own or one of the base's, win", () {
      const soldOut = ApiCode('shop.001');
      AppExtensions(
        errorText: (code, locale) => switch (code) {
          soldOut => 'sold out (${locale.languageCode})',
          ApiCode.notFound => 'we looked everywhere',
          _ => null,
        },
      ).applyStaticSettings();
      final l = lookupAppLocalizations(const Locale('vi'));
      String text(ApiCode code) => errorTextFor(ErrorMessage(message: 'SQL error 7', apiCode: code), l);
      expect(text(soldOut), 'sold out (vi)');
      expect(text(ApiCode.fromValue('shop.001')!), 'sold out (vi)');
      expect(text(ApiCode.notFound), 'we looked everywhere');
      expect(text(ApiCode.forbidden), l.forbidden);

      const AppExtensions().applyStaticSettings();
      expect(text(ApiCode.notFound), l.notFound);
    });

    test('needsOwnBackgroundSync when the background isolate needs the settings', () {
      expect(const AppExtensions().needsOwnBackgroundSync, isFalse);
      expect(const AppExtensions(pinnedCertificates: ['AB']).needsOwnBackgroundSync, isTrue);
      expect(const AppExtensions(responseEnvelope: PlainEnvelope()).needsOwnBackgroundSync, isTrue);
      // A session can end there, and must clear what the app stored.
      expect(const AppExtensions(storageKeys: [StorageKey.app('cart')]).needsOwnBackgroundSync, isTrue);
      expect(
        const AppExtensions(storageKeys: [StorageKey.app('intro', keptAfterSignOut: true)]).needsOwnBackgroundSync,
        isFalse,
      );
    });
  });

  group('pinnedCertificates', () {
    test('join the baseline, upper-cased', () {
      final store = PinningStore()..addBaseline(['ab12']);
      expect(store.effectiveFingerprints, contains('AB12'));
    });
  });

  group('checkFlavorMatchesBuild', () {
    test('a build without --flavor is not checked', () {
      expect(() => checkFlavorMatchesBuild(Flavor.dev, null), returnsNormally);
    });

    test('matching flavors pass', () {
      expect(() => checkFlavorMatchesBuild(Flavor.production, 'production'), returnsNormally);
      expect(() => checkFlavorMatchesBuild(Flavor.dev, 'dev'), returnsNormally);
      expect(() => checkFlavorMatchesBuild(Flavor.demo, 'staging'), returnsNormally);
    });

    test('a production package with a dev environment is refused', () {
      expect(() => checkFlavorMatchesBuild(Flavor.dev, 'production'), throwsStateError);
    });

    test('a production environment in a dev package is refused', () {
      expect(() => checkFlavorMatchesBuild(Flavor.production, 'dev'), throwsStateError);
    });
  });

  testWidgets('BootstrapErrorApp offers a retry', (tester) async {
    var retried = 0;
    await tester.pumpWidget(BootstrapErrorApp(onRetry: () => retried++));
    await tester.tap(find.byType(FilledButton));
    expect(retried, 1);
  });
}
