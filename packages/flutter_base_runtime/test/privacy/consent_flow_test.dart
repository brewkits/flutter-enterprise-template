import 'package:core_global_states/consent_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_context.dart' show rootNavigatorKey;
import 'package:flutter_base_core/l10n/localizations.dart' as core_l10n;
import 'package:flutter_base_runtime/app_extensions.dart';
import 'package:flutter_base_runtime/integration.dart';
import 'package:flutter_base_runtime/privacy/consent_flow.dart';
import 'package:flutter_base_testing/flutter_base_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

class _CrashReporter extends FlutterBaseIntegration {
  final received = <TelemetryConsent>[];

  @override
  String get name => 'crash reporter';

  @override
  Set<ConsentPurpose> get consentPurposes => {ConsentPurpose.crashReports};

  @override
  Future<void> applyConsent(TelemetryConsent consent) async => received.add(consent);
}

/// When the app asks for consent, and how the answer reaches the integrations.
void main() {
  late GetIt di;
  late InMemoryLocalStorage storage;
  late _CrashReporter reporter;

  setUp(() {
    di = GetIt.asNewInstance();
    storage = InMemoryLocalStorage();
    reporter = _CrashReporter();
    activeIntegrations = [reporter];
    di.registerSingleton<ConsentCubit>(ConsentCubit(storage));
  });

  tearDown(() => activeIntegrations = const []);

  test('startConsent hands the stored choices to the integrations, then every change', () async {
    await storage.write(
      StorageKey.telemetryConsent,
      const TelemetryConsent().withChoice(ConsentPurpose.crashReports, ConsentChoice.denied).encode(),
    );

    await startConsent(di, const AppExtensions());
    expect(reporter.received.single.allows(ConsentPurpose.crashReports), isFalse);

    await di.get<ConsentCubit>().choose({ConsentPurpose.crashReports: true});
    await pumpEventQueue();
    expect(reporter.received.last.allows(ConsentPurpose.crashReports), isTrue);
  });

  test('startConsent never throws: unreadable storage keeps everything withheld', () async {
    await storage.write(StorageKey.telemetryConsent, '{not consent');

    await expectLater(startConsent(di, const AppExtensions()), completes);
    expect(reporter.received.single.allows(ConsentPurpose.crashReports), isFalse);
  });

  // startConsent keeps one subscription for the app's life and cancels the
  // previous one; run it outside the widget test's fake clock, where that
  // cancel (from an earlier test) can complete.
  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      navigatorKey: rootNavigatorKey,
      localizationsDelegates: core_l10n.AppLocalizations.localizationsDelegates,
      supportedLocales: core_l10n.AppLocalizations.supportedLocales,
      home: const Scaffold(body: Text('home')),
    ));
  }

  testWidgets('a user who has not answered is asked, and the answer is stored', (tester) async {
    await tester.runAsync(() => startConsent(di, const AppExtensions()));
    await pumpApp(tester);

    final asking = askConsentIfNeeded(di);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Allow all'), findsOneWidget);

    await tester.tap(find.text('Allow all'));
    await tester.pumpAndSettle();
    await asking;

    expect(di.get<ConsentCubit>().state.allows(ConsentPurpose.crashReports), isTrue);
    expect(storage.values[StorageKey.telemetryConsent], isNotNull);
  });

  testWidgets('a user who already answered is not asked again', (tester) async {
    await tester.runAsync(() => startConsent(di, const AppExtensions()));
    await tester.runAsync(() => di.get<ConsentCubit>().chooseAll(granted: false));
    await pumpApp(tester);

    await askConsentIfNeeded(di);
    await tester.pumpAndSettle();

    expect(find.text('Allow all'), findsNothing);
  });

  testWidgets('an app that does not ask for consent shows nothing', (tester) async {
    await tester.runAsync(() => startConsent(di, const AppExtensions(consentMode: ConsentMode.notRequired)));
    await pumpApp(tester);

    await askConsentIfNeeded(di);
    await tester.pumpAndSettle();

    expect(find.text('Allow all'), findsNothing);
    expect(reporter.received.last.allows(ConsentPurpose.crashReports), isTrue);
  });
}
