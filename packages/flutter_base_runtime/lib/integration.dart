import 'package:core_domain/privacy/telemetry_consent.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_core/logger/log_level.dart';
import 'package:flutter_base_core/logger/log_tree.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:get_it/get_it.dart';

/// An optional service plugged into the base through
/// `AppExtensions.integrations`: crash reporting, analytics, push, device
/// security. The base runs without any; `flutter_base_firebase`,
/// `flutter_base_sentry` and `flutter_base_security` provide one each, and an
/// app can write its own.
///
/// Every hook is optional. A hook that throws is logged and skipped; an
/// [initialize] that throws leaves the integration out for the whole run.
abstract class FlutterBaseIntegration {
  const FlutterBaseIntegration();

  /// Shown in logs.
  String get name;

  /// What this integration sends off the device. With
  /// `ConsentMode.askFirst` the base asks the user for each purpose and,
  /// until they allow [ConsentPurpose.crashReports], calls none of
  /// [recordError], [recordFlutterError] or the [logTrees] for this
  /// integration. Analytics events are held back by the base's
  /// `IAnalyticsService` wrapper. Empty (the default) means it sends nothing
  /// the user has to agree to, as for a device-security check.
  Set<ConsentPurpose> get consentPurposes => const {};

  /// The user's choices, when they are first known and on every change, in
  /// the app and in the background isolate. Turn the SDK's own collection
  /// on or off here, for what it sends without the base (native crashes,
  /// automatic events).
  Future<void> applyConsent(TelemetryConsent consent) async {}

  /// Throws a [StateError] when [environment] lacks a value this integration
  /// cannot work without. The app then shows the configuration error screen
  /// instead of starting. Runs before [initialize].
  void validateEnvironment(IEnvironment environment) {}

  /// Runs once in `main()`, after the environment is loaded and before DI.
  Future<void> initialize(IEnvironment environment) async {}

  /// Runs in the background isolate before the headless outbox sync.
  /// Defaults to doing nothing; an integration whose services the outbox
  /// worker uses there (for example local notifications) sets itself up here.
  Future<void> initializeInBackground() async {}

  /// Log trees to plant once [initialize] succeeded. The base wraps each in
  /// `PiiRedactingTree`. [background] is true in the background isolate.
  List<LogTree> logTrees({required bool background}) => const [];

  /// Registers or replaces services after the base DI, in the app and in the
  /// background isolate. Re-registration is allowed. Runs before
  /// `AppExtensions.overrideDependencies`, so the app has the last word.
  Future<void> registerDependencies(GetIt di) async {}

  /// An uncaught error in a release build.
  void recordError(Object error, StackTrace stack, {required bool fatal}) {}

  /// A Flutter framework error in a release build.
  void recordFlutterError(FlutterErrorDetails details) {}

  /// What the user wrote on the crash screen about what they were doing.
  /// Sent only while the user allows crash reports.
  Future<void> recordUserFeedback(String message) async {}

  /// Added to the router's observers.
  List<NavigatorObserver> get navigatorObservers => const [];

  /// Runs once start-up has finished (router, push, deep links ready).
  Future<void> onStarted(GetIt di) async {}
}

/// The integrations whose [FlutterBaseIntegration.initialize] (or
/// `initializeInBackground`) succeeded in this isolate.
List<FlutterBaseIntegration> activeIntegrations = const [];

/// Initializes [integrations] and keeps the ones that succeeded in
/// [activeIntegrations].
Future<void> initializeIntegrations(
  List<FlutterBaseIntegration> integrations,
  Future<void> Function(FlutterBaseIntegration integration) initialize,
) async {
  final ready = <FlutterBaseIntegration>[];
  for (final integration in integrations) {
    try {
      await initialize(integration).timeout(const Duration(seconds: 30));
      ready.add(integration);
      Log.d('Integration ${integration.name}: ready');
    } on Object catch (e, stack) {
      Log.e('Integration ${integration.name}: initialize failed, left out', error: e, stackTrace: stack);
    }
  }
  activeIntegrations = List.unmodifiable(ready);
}

/// Calls [hook] on every active integration; a throw is logged and skipped.
Future<void> forEachIntegration(String hookName, Future<void> Function(FlutterBaseIntegration) hook) async {
  for (final integration in activeIntegrations) {
    try {
      await hook(integration);
    } on Object catch (e, stack) {
      Log.e('Integration ${integration.name}: $hookName failed', error: e, stackTrace: stack);
    }
  }
}

/// The user's choices as last handed to the integrations, or null before
/// they are known in this isolate (the stored choices are read once DI is
/// up). See [applyConsentToIntegrations].
TelemetryConsent? currentConsent;

/// Errors raised before [currentConsent] was known, sent once the user's
/// choice allows it. Bounded, and dropped if the user says no.
final List<_PendingError> _pendingErrors = [];
const int _maxPendingErrors = 20;

final class _PendingError {
  _PendingError(this.error, this.stack, {required this.fatal});
  final Object error;
  final StackTrace stack;
  final bool fatal;
}

/// Whether [integration] may report errors now.
bool integrationMayReport(FlutterBaseIntegration integration) {
  if (!integration.consentPurposes.contains(ConsentPurpose.crashReports)) return true;
  return currentConsent?.allows(ConsentPurpose.crashReports) ?? false;
}

/// Sends an uncaught error to every active integration the user's choices
/// allow. Before the choices are known the error is held, and sent once
/// they allow it.
void reportToIntegrations(Object error, StackTrace stack, {bool fatal = true}) {
  final waiting = currentConsent == null || currentConsent!.choiceFor(ConsentPurpose.crashReports) == ConsentChoice.unknown;
  if (waiting && activeIntegrations.any((i) => i.consentPurposes.contains(ConsentPurpose.crashReports))) {
    if (_pendingErrors.length < _maxPendingErrors) {
      _pendingErrors.add(_PendingError(error, stack, fatal: fatal));
    }
  }
  _sendError(error, stack, fatal: fatal);
}

void _sendError(Object error, StackTrace stack, {required bool fatal}) {
  for (final integration in activeIntegrations) {
    if (!integrationMayReport(integration)) continue;
    try {
      integration.recordError(error, stack, fatal: fatal);
    } on Object catch (e) {
      Log.w('Integration ${integration.name}: recordError failed', error: e);
    }
  }
}

/// Sends a Flutter framework error to every active integration the user's
/// choices allow.
void reportFlutterErrorToIntegrations(FlutterErrorDetails details) {
  for (final integration in activeIntegrations) {
    if (!integrationMayReport(integration)) continue;
    try {
      integration.recordFlutterError(details);
    } on Object catch (e) {
      Log.w('Integration ${integration.name}: recordFlutterError failed', error: e);
    }
  }
}

/// Sends the user's crash-screen [message] to every active integration the
/// user's choices allow.
Future<void> sendUserFeedbackToIntegrations(String message) =>
    forEachIntegration('recordUserFeedback', (integration) async {
      if (integrationMayReport(integration)) await integration.recordUserFeedback(message);
    });

/// Records [consent] as the user's choices and hands it to every active
/// integration's `applyConsent`. Errors held while the choices were unknown
/// are sent if crash reports are now allowed, and dropped if they are
/// refused.
Future<void> applyConsentToIntegrations(TelemetryConsent consent) async {
  currentConsent = consent;
  await forEachIntegration('applyConsent', (i) => i.applyConsent(consent));
  switch (consent.choiceFor(ConsentPurpose.crashReports)) {
    case ConsentChoice.granted:
      final pending = List.of(_pendingErrors);
      _pendingErrors.clear();
      for (final e in pending) {
        for (final integration in activeIntegrations) {
          if (!integration.consentPurposes.contains(ConsentPurpose.crashReports)) continue;
          try {
            integration.recordError(e.error, e.stack, fatal: e.fatal);
          } on Object catch (err) {
            Log.w('Integration ${integration.name}: recordError failed', error: err);
          }
        }
      }
    case ConsentChoice.denied:
      _pendingErrors.clear();
    case ConsentChoice.unknown:
      break;
  }
}

/// Wraps [tree] so it writes only while [integration] may report: an
/// integration's crash-report breadcrumbs follow the user's choice too.
LogTree consentGatedTree(FlutterBaseIntegration integration, LogTree tree) =>
    integration.consentPurposes.contains(ConsentPurpose.crashReports)
        ? _ConsentGatedTree(tree, () => integrationMayReport(integration))
        : tree;

class _ConsentGatedTree extends LogTree {
  _ConsentGatedTree(this._inner, this._allowed);

  final LogTree _inner;
  final bool Function() _allowed;

  @override
  LogTree? get delegate => _inner;

  @override
  void log(
    LogLevel level,
    dynamic message, {
    DateTime? time,
    Object? error,
    StackTrace? stackTrace,
    String name = '',
  }) {
    if (!_allowed()) return;
    _inner.log(level, message, time: time, error: error, stackTrace: stackTrace, name: name);
  }
}

/// Clears the consent state of this isolate. For tests.
@visibleForTesting
void resetConsentForTesting() {
  currentConsent = null;
  _pendingErrors.clear();
}
