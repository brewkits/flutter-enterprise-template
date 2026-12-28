import 'dart:async';

import 'package:injectable/injectable.dart';

// ── Typed payload ─────────────────────────────────────────────────────────────

/// Normalized, typed representation of an incoming push notification.
class PushPayload {
  const PushPayload({
    required this.title,
    required this.body,
    this.deepLink,
    this.data = const {},
  });

  final String title;
  final String body;

  /// If non-null, the UI should navigate to this route when the notification
  /// is tapped. Example: `/orders/123`.
  final String? deepLink;

  /// Raw key-value pairs sent with the notification.
  final Map<String, dynamic> data;

  @override
  String toString() => 'PushPayload(title=$title, deepLink=$deepLink)';
}

// ── Service interface ─────────────────────────────────────────────────────────

abstract class IPushNotificationService {
  /// Call once from `main()` before `runApp()`.
  Future<void> initialize();

  /// Stream of [PushPayload] the user has tapped (foreground + background tap).
  /// Subscribe in your root widget or router to trigger navigation.
  Stream<PushPayload> get onNotificationTap;

  /// Stream of [PushPayload] received while app is in foreground (display-only).
  Stream<PushPayload> get onForegroundMessage;

  /// Current push token (FCM in `flutter_base_firebase`). May be null before [initialize] completes or on
  /// platforms that do not support FCM (e.g. iOS Simulator without entitlement).
  String? get fcmToken;

  /// Request notification permission (iOS + Android 13+).
  /// Returns `true` if permission was granted.
  Future<bool> requestPermission();
}

/// Receives no notifications: the base default when no push integration is
/// added (`flutter_base_firebase` registers Firebase Cloud Messaging).
@LazySingleton(as: IPushNotificationService)
class NoopPushNotificationService implements IPushNotificationService {
  final _taps = StreamController<PushPayload>.broadcast();
  final _foreground = StreamController<PushPayload>.broadcast();

  @override
  Future<void> initialize() async {}

  @override
  Stream<PushPayload> get onNotificationTap => _taps.stream;

  @override
  Stream<PushPayload> get onForegroundMessage => _foreground.stream;

  @override
  String? get fcmToken => null;

  @override
  Future<bool> requestPermission() async => false;
}
