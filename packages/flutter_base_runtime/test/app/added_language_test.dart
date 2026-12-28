import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/l10n/localizations.dart' as core_l10n;
import 'package:flutter_base_core/l10n/localizations_en.dart' as core_en;
import 'package:flutter_base_core/presentation/global_states/language_cubit.dart';
import 'package:flutter_base_core/router/app_page_route.dart';
import 'package:flutter_base_runtime/app_extensions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/whole_app.dart';

const _arabic = Language(code: 'ar', name: 'العربية');

class _ArabicBaseStrings extends core_en.AppLocalizationsEn {
  _ArabicBaseStrings() : super('ar');

  @override
  String get loginTitle => 'مرحبا بعودتك';
}

class _ArabicDelegate extends LocalizationsDelegate<core_l10n.AppLocalizations> {
  const _ArabicDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'ar';
  @override
  Future<core_l10n.AppLocalizations> load(Locale locale) => SynchronousFuture(_ArabicBaseStrings());
  @override
  bool shouldReload(_ArabicDelegate old) => false;
}

/// An app adds a language the base does not have, and that is written from
/// right to left, without a change to the base.
void main() {
  final app = WholeApp()..install();
  tearDown(() => Language.supported = Language.values);

  TextDirection direction(WidgetTester tester, String text) => Directionality.of(tester.element(find.text(text)));

  testWidgets('a language with no strings for the base shows its screens in English, right to left', (tester) async {
    appExtensions = const AppExtensions(languages: [...Language.values, _arabic])..applyStaticSettings();
    await app.start(tester);
    await app.until(tester, () => app.location() == AppPageRoute.login, 'the login page');
    di<LanguageCubit>().setLanguage(_arabic);
    await app.until(tester, () => direction(tester, 'Welcome back') == TextDirection.rtl, 'right to left');
    expect(tester.takeException(), isNull);

    // Chosen once, it is still there after a restart.
    await app.stop(tester);
    await app.start(tester);
    await app.until(tester, () => app.location() == AppPageRoute.login, 'the login page');
    expect(di<LanguageCubit>().state, _arabic);
    await app.stop(tester);
  });

  testWidgets("the app's strings for the base are used, and the picker offers the language", (tester) async {
    appExtensions = const AppExtensions(
      languages: [_arabic, Language.english],
      localizationsDelegates: [_ArabicDelegate()],
    )..applyStaticSettings();
    await app.start(tester);
    await app.until(tester, () => app.location() == AppPageRoute.login, 'the login page');
    di<LanguageCubit>().setLanguage(_arabic);
    await app.until(tester, () => find.text('مرحبا بعودتك').evaluate().isNotEmpty, 'the Arabic title');

    await app.signIn(tester);
    di<GoRouter>().go(AppPageRoute.settings);
    await app.until(tester, () => find.text('العربية').evaluate().isNotEmpty, 'the settings page');
    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();
    expect(find.text('English'), findsWidgets);
    expect(find.text('日本語'), findsNothing);
    await tester.tap(find.text('English').last);
    await tester.pumpAndSettle();
    expect(di<LanguageCubit>().state, Language.english);
    // The requests the taps left running.
    for (var i = 0; i < 50; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump(const Duration(milliseconds: 20));
    }
    await app.stop(tester);
  });
}
