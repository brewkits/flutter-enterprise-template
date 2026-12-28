import 'package:blank_app/blank_environment.dart';
import 'package:blank_app/blank_extensions.dart';
import 'package:blank_app/blank_strings.dart';
import 'package:core_domain/constants/enum/app_theme.dart';
import 'package:core_network_api/core_network_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/constants/environment_validator.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_core/infrastructure/analytics/i_analytics_service.dart';
import 'package:flutter_base_ui/theme/light_theme.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

class _BaseAnalytics implements IAnalyticsService {
  @override
  Future<void> logEvent({required String name, Map<String, Object>? parameters}) async {}
  @override
  Future<void> setCurrentScreen({required String screenName, String? screenClassOverride}) async {}

  @override
  Future<void> setUserId(String? id) async {}
}

void main() {
  test('the app brings its own environment, and it passes the base validation', () {
    final env = blankExtensions.environment!();
    expect(env, isA<BlankEnvironment>());
    expect(env.flavor, Flavor.dev);
    expect(() => EnvironmentValidator.validate(env), returnsNormally);
  });

  test('it replaces the base analytics', () async {
    final di = GetIt.asNewInstance()..registerLazySingleton<IAnalyticsService>(_BaseAnalytics.new);
    await blankExtensions.applyOverridesTo(di);
    expect(di.get<IAnalyticsService>(), isA<LogOnlyAnalytics>());
  });

  test('it brands the theme from the base tokens', () {
    final base = LightTheme.self();
    final branded = blankExtensions.theme!(AppTheme.light, base);
    expect(branded.primaryColor, const Color(0xFF0F766E));
    expect(branded.cardColor, base.cardColor);
  });

  test('it reads a plain REST backend and keeps its settings in the background sync', () {
    expect(blankExtensions.responseEnvelope, isA<PlainEnvelope>());
    expect(blankExtensions.needsOwnBackgroundSync, isTrue);
    expect(blankExtensions.backgroundSync, same(blankBackgroundSync));
  });

  test('the welcome page is open before sign-in', () {
    expect(blankExtensions.openRoutes, contains(welcomePath));
    expect(blankExtensions.routes.map((r) => (r as dynamic).path), containsAll([welcomePath, cataloguePath]));
  });

  testWidgets('its own strings load through localizationsDelegates', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('vi'),
        supportedLocales: const [Locale('en'), Locale('vi')],
        localizationsDelegates: [
          ...blankExtensions.localizationsDelegates,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const WelcomePage(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Chào mừng đến Blank App'), findsOneWidget);
    expect(BlankStrings.of(tester.element(find.byType(WelcomePage))).locale.languageCode, 'vi');
  });
}
