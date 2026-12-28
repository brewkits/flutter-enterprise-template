import 'dart:io';

import 'package:core_domain/constants/enum/app_theme.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_base_core/app/force_update_screen.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/presentation/global_states/theme_cubit.dart';
import 'package:flutter_base_core/router/app_page_route.dart';
import 'package:flutter_base_runtime/app_extensions.dart';
import 'package:flutter_base_runtime/error_screens/error_screens.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/whole_app.dart';

/// Every screen of the base, in both themes, on a small phone (360 x 640) at
/// normal and at double text size, from right to left, and on a tablet held
/// both ways: nothing overflows, text is readable
/// against its background (WCAG AA), everything that can be tapped is large
/// enough and has a name for a screen reader.
class _Provider implements SocialSignIn {
  @override
  String get id => 'google';
  @override
  String get name => 'Google';
  @override
  Widget logo(BuildContext context) => const Icon(Icons.login);
  @override
  Future<bool> isAvailable() async => true;
  @override
  Future<SocialCredential?> authenticate() async => null;
  @override
  Future<void> signOut() async {}
}

/// The contrast check takes the most frequent dark and light pixels for the
/// text and its background. In a word this short most pixels are the blurred
/// edges of its letters, on some machines more than are its real colour.
const _tooShortToMeasure = 3;

/// Whether the colour that [text] is given is readable on its background: of
/// the two colours in [report], the one further from it. A blurred edge lies
/// between the two.
bool _readableAsDrawn(String text, String report) {
  final measured = [
    for (final c in RegExp(r'red: ([\d.]+), green: ([\d.]+), blue: ([\d.]+)').allMatches(report))
      Color.from(alpha: 1, red: double.parse(c[1]!), green: double.parse(c[2]!), blue: double.parse(c[3]!)),
  ];
  final drawn = [
    for (final e in find.descendant(of: find.text(text), matching: find.byType(RichText)).evaluate())
      (e.widget as RichText).text.style?.color,
  ];
  double contrast(Color a, Color b) {
    final (la, lb) = (a.computeLuminance() + 0.05, b.computeLuminance() + 0.05);
    return la > lb ? la / lb : lb / la;
  }

  return measured.length == 2 &&
      drawn.isNotEmpty &&
      drawn.every((color) => color != null && color.a == 1 && measured.any((m) => contrast(color, m) >= 4.5));
}

void main() {
  final app = WholeApp()..install();

  setUpAll(() async {
    // The font of a real Android phone: the block font of the tests is twice
    // as wide.
    final fonts = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    final roboto = FontLoader('Roboto');
    for (final weight in ['Regular', 'Medium', 'Bold']) {
      roboto.addFont(File('$fonts/Roboto-$weight.ttf').readAsBytes().then(ByteData.sublistView));
    }
    await roboto.load();
  });

  Future<List<String>> problems(WidgetTester tester, String screen) async {
    final found = <String>[];
    final overflow = tester.takeException();
    if (overflow != null) found.add('$screen: ${'$overflow'.split('\n').first}');
    for (final guideline in [
      androidTapTargetGuideline,
      iOSTapTargetGuideline,
      labeledTapTargetGuideline,
      textContrastGuideline,
    ]) {
      final result = await guideline.evaluate(tester);
      if (result.passed) continue;
      // Of each node: its name, what was expected and what was found.
      final reason = result.reason!.replaceAll('\n', ' ');
      for (final node in reason.split('SemanticsNode#').skip(1)) {
        final name = RegExp('label: "([^"]*)').firstMatch(node)?[1] ?? 'no name at ${node.split('),').first}';
        final expected = RegExp(r'[Ee]xpected (?:contrast|tap)[^.]*(?:\.\d[^.]*)*').firstMatch(node)?[0];
        if (name.length <= _tooShortToMeasure && _readableAsDrawn(name, node)) continue;
        final colors = RegExp(r'(light|dark) - Color\([^)]*\)').allMatches(node).map((m) => m[0]).join(' ');
        found.add('$screen: "$name": $expected $colors');
      }
    }
    return found;
  }

  for (final (name, scale, size, direction) in [
    ('at normal text size', 1.0, const Size(360, 640), TextDirection.ltr),
    ('at double text size', 2.0, const Size(360, 640), TextDirection.ltr),
    ('from right to left', 1.0, const Size(360, 640), TextDirection.rtl),
    ('on a tablet', 1.0, const Size(820, 1180), TextDirection.ltr),
    ('on a tablet on its side', 1.0, const Size(1180, 820), TextDirection.ltr),
  ]) {
    testWidgets('the screens of the app $name', (tester) async {
      appExtensions = AppExtensions(
        appBuilder: (_, child) => Directionality(textDirection: direction, child: child!),
        overrideDependencies: (di) async => di.registerSingleton<SocialSignInProviders>(SocialSignInProviders([_Provider()])),
      );
      final semantics = tester.ensureSemantics();
      final found = <String>[];
      await app.start(tester);
      await app.signIn(tester);
      tester.view.physicalSize = size * 3;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      Future<void> look(AppTheme theme, String name) async {
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 500));
        }
        found.addAll(await problems(tester, '$name ${theme.name}'));
        // And what is below the fold.
        final scrollable = find.byType(Scrollable);
        if (scrollable.evaluate().isNotEmpty) {
          await tester.drag(scrollable.first, const Offset(0, -3000), warnIfMissed: false);
          await tester.pump(const Duration(seconds: 1));
          found.addAll(await problems(tester, '$name ${theme.name} end'));
        }
      }

      for (final theme in [AppTheme.light, AppTheme.dark]) {
        di<ThemeCubit>().setTheme(theme);
        for (final route in [AppPageRoute.home, AppPageRoute.settings]) {
          di<GoRouter>().go(route);
          await look(theme, route);
        }
      }
      await app.signOut(tester);
      for (final theme in [AppTheme.light, AppTheme.dark]) {
        di<ThemeCubit>().setTheme(theme);
        await look(theme, AppPageRoute.login);
        expect(find.text('Continue with Google'), findsOneWidget);
      }
      expect(found, isEmpty, reason: found.join('\n'));
      await app.stop(tester);
      semantics.dispose();
    });

  }

  for (final scale in [1.0, 2.0]) {
    testWidgets('the screens that stand on their own at ${scale}x', (tester) async {
      final semantics = tester.ensureSemantics();
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final found = <String>[];
      for (final (name, screen) in [
        ('force update', const MaterialApp(home: ForceUpdateScreen())),
        ('pinning', const SslPinningErrorApp()),
        ('environment', const EnvErrorApp(message: 'xApiKey is empty for flavor staging. Set it in .env.')),
        ('start-up', BootstrapErrorApp(onRetry: () {})),
        ('crash', MaterialApp(home: CrashFeedbackScreen(details: FlutterErrorDetails(exception: Exception('x'))))),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(screen);
        await tester.pump(const Duration(seconds: 1));
        found.addAll(await problems(tester, name));
      }
      expect(found, isEmpty, reason: found.join('\n'));
      semantics.dispose();
    });
  }
}
