import 'dart:async';

import 'package:core_global_states/consent_cubit.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/services/push_notification_service.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:flutter_base_core/utils/request_permission.dart';
import 'package:flutter_base_runtime/app_extensions.dart';
import 'package:flutter_base_runtime/privacy/consent_flow.dart';

/// Asks for the permissions the app wants at startup, once the first real
/// screen is on display.
///
/// Before this, App Tracking Transparency was requested in `main()` before
/// `runApp` and notifications during bootstrap, both while the native splash
/// was still up. The user saw permission dialogs before seeing the app, and
/// on recent iOS versions the ATT prompt is silently dropped when the app is
/// not yet active, leaving the status at "not determined" for good.
///
/// Asking after the first frame keeps the dialogs in front of the app and
/// lets startup finish without waiting on the user. The prompts run one at a
/// time (iOS shows only one system dialog at once), ATT first, and at most
/// once per process: a Phoenix rebirth does not ask again.
///
/// The app's own consent sheet (analytics, crash reports) comes first, when
/// the user has not answered it. ATT is then asked only if the user did not
/// refuse analytics: asking for tracking right after a "no" to usage
/// statistics would be pointless and reads as pushy.
class StartupPermissionPrompter {
  StartupPermissionPrompter({
    required Future<void> Function() requestTracking,
    required Future<bool> Function() requestNotifications,
    Future<void> Function()? waitUntilForeground,
    Future<void> Function()? askConsent,
    bool Function()? trackingAllowed,
  }) : _requestTracking = requestTracking,
       _requestNotifications = requestNotifications,
       _waitUntilForeground = waitUntilForeground ?? waitUntilAppResumed,
       _askConsent = askConsent,
       _trackingAllowed = trackingAllowed;

  final Future<void> Function() _requestTracking;
  final Future<bool> Function() _requestNotifications;
  final Future<void> Function() _waitUntilForeground;
  final Future<void> Function()? _askConsent;
  final bool Function()? _trackingAllowed;

  Future<void>? _run;

  /// Runs the prompts once. Later calls return the first run's future.
  /// Never throws: a failed prompt is logged and the next one still runs.
  Future<void> run() => _run ??= _runOnce();

  Future<void> _runOnce() async {
    try {
      await _waitUntilForeground();
    } on Object catch (e, stack) {
      Log.e('StartupPermissions: waiting for foreground failed', error: e, stackTrace: stack);
    }

    try {
      await _askConsent?.call();
    } on Object catch (e, stack) {
      Log.e('StartupPermissions: consent sheet failed', error: e, stackTrace: stack);
    }

    try {
      if (_trackingAllowed?.call() ?? true) await _requestTracking();
    } on Object catch (e, stack) {
      Log.e('StartupPermissions: tracking request failed', error: e, stackTrace: stack);
    }

    try {
      await _requestNotifications();
    } on Object catch (e, stack) {
      Log.e('StartupPermissions: notification request failed', error: e, stackTrace: stack);
    }
  }
}

/// Completes once the app is in the foreground ([AppLifecycleState.resumed]).
///
/// System permission dialogs are only shown to an active app.
Future<void> waitUntilAppResumed() {
  final binding = WidgetsBinding.instance;
  final state = binding.lifecycleState;
  if (state == null || state == AppLifecycleState.resumed) {
    return Future<void>.value();
  }
  final completer = Completer<void>();
  late final AppLifecycleListener listener;
  listener = AppLifecycleListener(
    binding: binding,
    onResume: () {
      listener.dispose();
      if (!completer.isCompleted) completer.complete();
    },
  );
  return completer.future;
}

/// Whether to ask for App Tracking Transparency: only for an app that
/// tracks ([AppExtensions.requestsTracking]), and not after the user said no
/// to analytics.
bool shouldAskForTracking({required bool requestsTracking, ConsentCubit? consent}) {
  if (!requestsTracking) return false;
  if (consent == null || !consent.purposes.contains(ConsentPurpose.analytics)) return true;
  return consent.state.choiceFor(ConsentPurpose.analytics) != ConsentChoice.denied;
}

/// The app's prompter: the consent sheet, ATT on iOS, then the notification
/// permission.
final startupPermissions = StartupPermissionPrompter(
  askConsent: () => askConsentIfNeeded(di),
  trackingAllowed: () => shouldAskForTracking(
    requestsTracking: appExtensions.requestsTracking,
    consent: di.isRegistered<ConsentCubit>() ? di.get<ConsentCubit>() : null,
  ),
  requestTracking: requestAttPermission,
  requestNotifications: () => di.get<IPushNotificationService>().requestPermission(),
);

/// Schedules [startupPermissions] after the current frame has been drawn.
void requestStartupPermissionsAfterFrame() {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(startupPermissions.run());
  });
}
