import 'package:core_domain/privacy/telemetry_consent.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/infrastructure/analytics/i_analytics_service.dart';
import 'package:flutter_base_core/logger/log_level.dart';
import 'package:flutter_base_core/logger/log_tree.dart';
import 'package:flutter_base_core/l10n/localizations.dart' as core_l10n;
import 'package:flutter_base_runtime/integration.dart';
import 'package:flutter_base_runtime/privacy/consent_gated_analytics_service.dart';
import 'package:flutter_base_runtime/privacy/consent_sheet.dart';
import 'package:flutter_test/flutter_test.dart';

class _CrashReporter extends FlutterBaseIntegration {
  final errors = <Object>[];
  final applied = <TelemetryConsent>[];

  @override
  String get name => 'crash';

  @override
  Set<ConsentPurpose> get consentPurposes => const {ConsentPurpose.crashReports};

  @override
  void recordError(Object error, StackTrace stack, {required bool fatal}) => errors.add(error);

  @override
  Future<void> applyConsent(TelemetryConsent consent) async => applied.add(consent);
}

class _DeviceCheck extends FlutterBaseIntegration {
  final errors = <Object>[];

  @override
  String get name => 'device';

  @override
  void recordError(Object error, StackTrace stack, {required bool fatal}) => errors.add(error);
}

class _Tree extends LogTree {
  final messages = <Object?>[];

  @override
  void log(LogLevel level, dynamic message, {DateTime? time, Object? error, StackTrace? stackTrace, String name = ''}) =>
      messages.add(message);
}

class _Analytics extends IAnalyticsService {
  final events = <String>[];
  String? userId = 'kept';

  @override
  Future<void> logEvent({required String name, Map<String, Object>? parameters}) async => events.add(name);

  @override
  Future<void> setCurrentScreen({required String screenName, String? screenClassOverride}) async =>
      events.add('screen:$screenName');

  @override
  Future<void> setUserId(String? id) async => userId = id;
}

const _granted = TelemetryConsent({ConsentPurpose.crashReports: ConsentChoice.granted});
const _denied = TelemetryConsent({ConsentPurpose.crashReports: ConsentChoice.denied});

void main() {
  late _CrashReporter crash;
  late _DeviceCheck device;

  setUp(() async {
    resetConsentForTesting();
    crash = _CrashReporter();
    device = _DeviceCheck();
    await initializeIntegrations([crash, device], (_) async {});
  });

  tearDown(() async {
    resetConsentForTesting();
    await initializeIntegrations(const [], (_) async {});
  });

  test('holds crash reports until the user answers, then sends them when allowed', () async {
    reportToIntegrations(StateError('early'), StackTrace.current);
    expect(crash.errors, isEmpty, reason: 'nothing is sent before the choice is known');
    expect(device.errors, hasLength(1), reason: 'an integration without purposes is not held');

    await applyConsentToIntegrations(const TelemetryConsent());
    expect(crash.errors, isEmpty, reason: 'still no answer');

    await applyConsentToIntegrations(_granted);
    expect(crash.errors, hasLength(1));
    expect(crash.applied.last, _granted);

    reportToIntegrations(StateError('later'), StackTrace.current);
    expect(crash.errors, hasLength(2));
  });

  test('drops held reports and sends nothing when the user refuses', () async {
    reportToIntegrations(StateError('early'), StackTrace.current);
    await applyConsentToIntegrations(_denied);
    reportToIntegrations(StateError('later'), StackTrace.current);
    await applyConsentToIntegrations(_granted);
    expect(crash.errors.map((e) => (e as StateError).message), isNot(contains('early')));
    expect(crash.errors, isEmpty, reason: 'held errors were dropped on the no');
  });

  test('a crash reporter log tree writes only while crash reports are allowed', () async {
    final tree = _Tree();
    final gated = consentGatedTree(crash, tree);
    expect(gated.delegate, same(tree));
    gated.log(LogLevel.error, 'before');
    await applyConsentToIntegrations(_granted);
    gated.log(LogLevel.error, 'after');
    await applyConsentToIntegrations(_denied);
    gated.log(LogLevel.error, 'refused');
    expect(tree.messages, ['after']);
    expect(consentGatedTree(device, tree), same(tree));
  });

  test('analytics pass through only while allowed; clearing the user id always goes', () async {
    final inner = _Analytics();
    var allowed = false;
    final gated = ConsentGatedAnalyticsService(inner, allowed: () => allowed);
    await gated.logEvent(name: 'refused');
    await gated.setUserId('42');
    expect(inner.events, isEmpty);
    expect(inner.userId, 'kept');
    await gated.setUserId(null);
    expect(inner.userId, isNull);
    allowed = true;
    await gated.logEvent(name: 'allowed');
    await gated.setCurrentScreen(screenName: 'home');
    expect(inner.events, ['allowed', 'screen:home']);
  });

  group('ConsentSheet', () {
    Future<Map<ConsentPurpose, bool>?> pump(WidgetTester tester, Future<void> Function() act) async {
      Map<ConsentPurpose, bool>? answer;
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: core_l10n.AppLocalizations.localizationsDelegates,
        supportedLocales: core_l10n.AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ConsentSheet(
            purposes: ConsentPurpose.values.toSet(),
            onSubmit: (choices) => answer = choices,
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await act();
      await tester.pumpAndSettle();
      return answer;
    }

    testWidgets('"Don\'t allow" refuses everything in one tap', (tester) async {
      final answer = await pump(tester, () => tester.tap(find.text("Don't allow")));
      expect(answer, {ConsentPurpose.analytics: false, ConsentPurpose.crashReports: false});
    });

    testWidgets('"Allow all" grants everything', (tester) async {
      final answer = await pump(tester, () => tester.tap(find.text('Allow all')));
      expect(answer, {ConsentPurpose.analytics: true, ConsentPurpose.crashReports: true});
    });

    testWidgets('choosing for each starts with every switch off', (tester) async {
      final answer = await pump(tester, () async {
        await tester.tap(find.text('Choose for each'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Crash reports'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save choices'));
      });
      expect(answer, {ConsentPurpose.analytics: false, ConsentPurpose.crashReports: true});
    });
  });
}
