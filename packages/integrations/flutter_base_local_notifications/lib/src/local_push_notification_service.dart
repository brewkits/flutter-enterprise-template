import 'dart:async';

import 'package:flutter_base_core/services/push_notification_service.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:flutter_base_local_notifications/src/local_notifications.dart';

/// [IPushNotificationService] without a push provider: no remote messages
/// and no token, but taps on the app's own local notifications (outbox
/// delivery notices) and the permission to show them.
///
/// A tap reaches [onNotificationTap] as a [PushPayload] with its deep link,
/// which the base routes; signed out, the router keeps it for after the
/// login. A tap that launched the app is replayed to the first listener.
class LocalPushNotificationService implements IPushNotificationService {
  LocalPushNotificationService(this._notifications) {
    _taps = StreamController<PushPayload>.broadcast(onListen: _replayLaunchTap);
  }

  final LocalNotifications _notifications;
  late final StreamController<PushPayload> _taps;
  final _foreground = StreamController<PushPayload>.broadcast();

  /// A tap that arrived (or launched the app) before anyone listened.
  PushPayload? _pending;

  @override
  Future<void> initialize() async {
    try {
      await _notifications.ensureInitialized(onTap: (link) => _emit(PushPayload(title: '', body: '', deepLink: link)));
      final launched = await _notifications.launchDeepLink();
      if (launched != null) {
        Log.d('LocalPushNotificationService: the app was opened from a notification');
        _emit(PushPayload(title: '', body: '', deepLink: launched));
      }
    } on Object catch (e, stack) {
      // No plugin (a test, an unsupported platform): notifications are
      // simply not available.
      Log.e('LocalPushNotificationService: could not start', error: e, stackTrace: stack);
    }
  }

  void _emit(PushPayload payload) {
    if (_taps.hasListener) {
      _taps.add(payload);
    } else {
      _pending = payload;
    }
  }

  void _replayLaunchTap() {
    final pending = _pending;
    if (pending == null) return;
    _pending = null;
    scheduleMicrotask(() => _taps.add(pending));
  }

  @override
  Stream<PushPayload> get onNotificationTap => _taps.stream;

  /// Always empty: there is no push provider.
  @override
  Stream<PushPayload> get onForegroundMessage => _foreground.stream;

  /// Always null: there is no push provider.
  @override
  String? get fcmToken => null;

  @override
  Future<bool> requestPermission() async {
    try {
      return await _notifications.requestPermission();
    } on Object catch (e) {
      Log.w('LocalPushNotificationService: permission not asked: $e');
      return false;
    }
  }
}
