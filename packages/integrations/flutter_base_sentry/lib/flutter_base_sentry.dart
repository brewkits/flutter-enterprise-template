/// Sentry for an app on flutter_base: uncaught errors, warning and error
/// logs with breadcrumbs, and navigation. Add it with
/// `AppExtensions(integrations: [SentryIntegration()])`.
library;

import 'package:core_domain/privacy/telemetry_consent.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_core/logger/log_tree.dart';
import 'package:flutter_base_core/logger/pii_sanitizer.dart';
import 'package:flutter_base_runtime/integration.dart';
import 'package:flutter_base_sentry/src/sentry_log_sink.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

export 'package:flutter_base_sentry/src/sentry_log_sink.dart' show SentryLogSink, SinkLogTree;

/// Reports to Sentry. The DSN defaults to `--dart-define=SENTRY_DSN=...`.
///
/// The Sentry SDK starts only once the user allows crash reports
/// ([applyConsent]), and closes when they take it back: started earlier, its
/// own native and Dart handlers would send before the user had answered.
class SentryIntegration extends FlutterBaseIntegration {
  const SentryIntegration({this.dsn = const String.fromEnvironment('SENTRY_DSN')});

  final String dsn;

  static IEnvironment? _environment;
  static Future<void>? _starting;

  @override
  String get name => 'Sentry';

  @override
  Set<ConsentPurpose> get consentPurposes => const {ConsentPurpose.crashReports};

  @override
  Future<void> initialize(IEnvironment environment) async => _environment = environment;

  @override
  Future<void> applyConsent(TelemetryConsent consent) async {
    final environment = _environment;
    if (environment == null) return;
    if (consent.allows(ConsentPurpose.crashReports)) {
      if (Sentry.isEnabled) return;
      await (_starting ??= _start(environment).whenComplete(() => _starting = null));
    } else if (Sentry.isEnabled) {
      await Sentry.close();
    }
  }

  Future<void> _start(IEnvironment environment) => SentryFlutter.init((options) {
    options
      ..dsn = dsn
      ..tracesSampleRate = kDebugMode ? 0.0 : 0.2
      // Profiling is marked experimental in sentry_flutter.
      // ignore: experimental_member_use
      ..profilesSampleRate = kDebugMode ? 0.0 : 0.1
      ..sendDefaultPii = false
      ..beforeSend = withoutPersonalData
      ..environment = environment.flavor.name;
  });

  /// Masks what the text of an exception or a message may hold, whoever
  /// reported it: the base, or Sentry's own handlers.
  @visibleForTesting
  static SentryEvent withoutPersonalData(SentryEvent event, Hint hint) {
    for (final exception in event.exceptions ?? const <SentryException>[]) {
      exception.value = PiiSanitizer.sanitize(exception.value) as String?;
    }
    final message = event.message;
    if (message != null) event.message = SentryMessage('${PiiSanitizer.sanitize(message.formatted)}');
    return event;
  }

  // Sentry is not started in the background isolate, so no tree there.
  @override
  List<LogTree> logTrees({required bool background}) => [if (!background) SinkLogTree(const SentryLogSink())];

  // Sentry's static calls do nothing while the SDK is not started.
  @override
  void recordError(Object error, StackTrace stack, {required bool fatal}) {
    Sentry.captureException(error, stackTrace: stack);
  }

  @override
  void recordFlutterError(FlutterErrorDetails details) {
    Sentry.captureException(details.exception, stackTrace: details.stack);
  }

  @override
  Future<void> recordUserFeedback(String message) => Sentry.captureFeedback(
    SentryFeedback(message: message),
    hint: Hint.withMap({'source': 'crash_feedback_screen'}),
  );

  @override
  List<NavigatorObserver> get navigatorObservers => [SentryNavigatorObserver()];
}
