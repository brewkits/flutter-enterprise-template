import 'package:core_domain/privacy/telemetry_consent.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_core/logger/log_level.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:flutter_base_sentry/flutter_base_sentry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

class _Environment extends Fake implements IEnvironment {
  @override
  Flavor get flavor => Flavor.staging;
}

class _RecordingSink implements LogSink {
  final breadcrumbs = <String>[];
  final errors = <String>[];

  @override
  void onBreadcrumb(String message, {String category = 'log'}) => breadcrumbs.add(message);

  @override
  void onError(Object? error, StackTrace? stackTrace, {required String message}) => errors.add(message);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const integration = SentryIntegration(dsn: 'https://key@localhost/1');
  const granted = TelemetryConsent({ConsentPurpose.crashReports: ConsentChoice.granted});
  const denied = TelemetryConsent({ConsentPurpose.crashReports: ConsentChoice.denied});

  setUp(() {
    // The native SDK is not there in tests.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('sentry_flutter'),
      (_) async => null,
    );
  });
  tearDown(Sentry.close);

  test('asks for crash reports only', () {
    expect(integration.consentPurposes, {ConsentPurpose.crashReports});
  });

  test('does not start before the user has answered, or after a no', () async {
    await integration.initialize(_Environment());
    await integration.applyConsent(const TelemetryConsent());
    expect(Sentry.isEnabled, isFalse);

    await integration.applyConsent(denied);
    expect(Sentry.isEnabled, isFalse);

    await integration.applyConsent(
      const TelemetryConsent({ConsentPurpose.analytics: ConsentChoice.granted}),
    );
    expect(Sentry.isEnabled, isFalse, reason: 'analytics is another question');
  });

  test('starts on a yes, and stops when it is taken back', () async {
    await integration.initialize(_Environment());
    await integration.applyConsent(granted);
    expect(Sentry.isEnabled, isTrue);

    await integration.applyConsent(denied);
    expect(Sentry.isEnabled, isFalse);
  });

  test('plants no log tree in the background isolate, where Sentry never starts', () {
    expect(integration.logTrees(background: true), isEmpty);
    expect(integration.logTrees(background: false), hasLength(1));
  });

  test('reporting without a running SDK does nothing', () {
    expect(() => integration.recordError(StateError('x'), StackTrace.current, fatal: true), returnsNormally);
    expect(() => integration.recordFlutterError(FlutterErrorDetails(exception: StateError('x'))), returnsNormally);
  });

  test('debug builds send no logs', () {
    final sink = _RecordingSink();
    SinkLogTree(sink).log(LogLevel.error, 'message');
    expect(sink.breadcrumbs, isEmpty);
    expect(sink.errors, isEmpty);
  });

  test('personal data stays out of events and breadcrumbs', () {
    final event = SentryIntegration.withoutPersonalData(
      SentryEvent(
        message: SentryMessage('login of alice@example.com failed'),
        exceptions: [SentryException(type: 'Exception', value: 'no user bob@example.com')],
      ),
      Hint(),
    );
    expect(event.message!.formatted, 'login of ***EMAIL*** failed');
    expect(event.exceptions!.single.value, 'no user ***EMAIL***');

    final sink = _RecordingSink();
    SinkLogTree(sink, enabled: true)
      ..log(LogLevel.debug, {'email_sent_to': 'bob@example.com', 'password': 'hunter2'})
      ..log(LogLevel.error, 'carol@example.com not found');
    expect(sink.breadcrumbs, [
      'DEBUG: {email_sent_to: ***EMAIL***, password: ***MASKED***}',
      'ERROR: ***EMAIL*** not found',
    ]);
    expect(sink.errors, ['***EMAIL*** not found']);
  });

  test('before Sentry is started every report is dropped without an error', () async {
    integration
      ..recordError(StateError('x'), StackTrace.current, fatal: true)
      ..recordFlutterError(FlutterErrorDetails(exception: StateError('y')));
    await integration.recordUserFeedback('it froze');
    const SentryLogSink()
      ..onBreadcrumb('tapped')
      ..onError(null, null, message: 'm');
    expect(integration.navigatorObservers.single, isA<SentryNavigatorObserver>());
    expect(integration.logTrees(background: true), isEmpty);
    expect(integration.logTrees(background: false).single, isA<SinkLogTree>());
  });
}
