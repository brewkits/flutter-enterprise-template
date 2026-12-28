import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_base_core/services/push_notification_service.dart';

import 'package:flutter_base_core/services/deep_link_policy.dart';
import 'package:flutter_base_core/utils/log_util.dart';

// ── Background handler (top-level, required by FCM) ─────────────────────────

/// Must be a top-level function — FCM runs it in a background isolate.
/// Keep it lightweight: persist data if needed, but NO UI operations.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  Log.d(
    'FCM [BG] id=${message.messageId} title=${message.notification?.title}',
  );
  // If you need Firebase in the background isolate, initialize it here:
  // await Firebase.initializeApp();
}

/// The [PushPayload] of an FCM [message].
PushPayload pushPayloadFromMessage(RemoteMessage message) {
    return PushPayload(
      title: message.notification?.title ?? '',
      body: message.notification?.body ?? '',
      // Anyone who can send a push chooses this value: only safe in-app
      // locations are kept (see DeepLinkPolicy).
      deepLink: DeepLinkPolicy.standard.sanitize(
        message.data['deep_link'] as String?,
      ),
      data: Map<String, dynamic>.from(message.data),
    );
  }


// ── Android notification channel ──────────────────────────────────────────────

/// Default high-importance channel — required for Android 8+.
const _kDefaultChannel = AndroidNotificationChannel(
  'default_channel',
  'General Notifications',
  description: 'Default channel for app notifications.',
  importance: Importance.high,
);

// ── Implementation ─────────────────────────────────────────────────────────────

/// Firebase Cloud Messaging with local notifications for foreground
/// messages. Registered by `FirebaseIntegration`.
class FirebasePushNotificationService implements IPushNotificationService {
  FirebasePushNotificationService({
    @visibleForTesting FirebaseMessaging? messaging,
    @visibleForTesting FlutterLocalNotificationsPlugin? localNotifications,
  }) : _messaging = messaging ?? (_enabled ? FirebaseMessaging.instance : null),
       _localNotifications = localNotifications ?? FlutterLocalNotificationsPlugin() {
    _tapController = StreamController<PushPayload>.broadcast(
      onListen: () {
        if (_initialPayload != null && !_initialPayloadDelivered) {
          _initialPayloadDelivered = true;
          scheduleMicrotask(() {
            if (_initialPayload != null) {
              _tapController.add(_initialPayload!);
              _initialPayload = null;
            }
          });
        }
      },
    );
  }

  static const bool _enabled = bool.fromEnvironment('ENABLE_FIREBASE', defaultValue: true);
  final FirebaseMessaging? _messaging;
  final FlutterLocalNotificationsPlugin _localNotifications;

  late final StreamController<PushPayload> _tapController;
  final StreamController<PushPayload> _foregroundController =
      StreamController<PushPayload>.broadcast();

  final List<StreamSubscription<Object?>> _subscriptions = [];

  PushPayload? _initialPayload;
  bool _initialPayloadDelivered = false;

  String? _fcmToken;

  @override
  String? get fcmToken => _fcmToken;

  @override
  Stream<PushPayload> get onNotificationTap => _tapController.stream;

  @override
  Stream<PushPayload> get onForegroundMessage => _foregroundController.stream;

  // ── initialize ─────────────────────────────────────────────────────────────

  @override
  Future<void> initialize() async {
    // Setup Android notification channel.
    await _setupAndroidChannel();

    // Initialize flutter_local_notifications (for foreground display on Android).
    await _initLocalNotifications();

    if (_enabled && _messaging != null) {
      // 1. Register the top-level background handler FIRST.
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      // iOS hides pushes while the app is open unless told otherwise.
      await _messaging.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);

      // 2. Subscribe to foreground messages.
      _subscriptions.add(FirebaseMessaging.onMessage.listen(_handleForegroundMessage));

      // 3. Handle tap when app was in background (resumed from notification).
      _subscriptions.add(FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationTap));

      // 4. Handle tap when app was terminated (launched from notification).
      final initialMessage = await _messaging.getInitialMessage();
      if (initialMessage != null) {
        Log.d(
          'PushNotificationService: app launched from terminated state via notification',
        );
        _handleNotificationTap(initialMessage);
      }

      // 5. Fetch FCM token.
      await _fetchToken();

      // 6. Listen for token refreshes (happens after reinstall or token expiry).
      _subscriptions.add(
        _messaging.onTokenRefresh.listen((newToken) {
          Log.d('PushNotificationService: FCM token refreshed');
          _fcmToken = newToken;
        }),
      );

      Log.d('PushNotificationService: initialized. token: ${_fcmToken == null ? 'none' : 'present'}');
    } else {
      Log.d('PushNotificationService: Firebase disabled. Running local notifications only.');
    }
  }

  // ── requestPermission ──────────────────────────────────────────────────────

  @override
  Future<bool> requestPermission() async {
    if (!_enabled || _messaging == null) {
      // Local notification permission request
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final granted = await _localNotifications
            .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin>()
            ?.requestPermissions(alert: true, badge: true, sound: true);
        return granted ?? false;
      }
      return true;
    }
    
    final settings = await _messaging.requestPermission();

    final granted =
        settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;

    Log.d(
      'PushNotificationService: permission=${settings.authorizationStatus.name} granted=$granted',
    );

    if (!granted) {
      Log.d('PushNotificationService: notification permission denied by user');
    }

    return granted;
  }

  // ── Private helpers ────────────────────────────────────────────────────────

  Future<void> _setupAndroidChannel() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;

    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    await androidPlugin?.createNotificationChannel(_kDefaultChannel);
    Log.d('PushNotificationService: Android notification channel created');
  }

  /// Set once the app has initialized flutter_local_notifications with its
  /// tap handler. The plugin is one instance per isolate, so others that show
  /// local notifications (`LocalNotificationNoticeSink`) must not initialize
  /// it again: that would replace the tap handler and taps would go nowhere.
  static bool localNotificationsReady = false;

  Future<void> _initLocalNotifications() async {
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/launcher_icon',
    );
    const iosSettings = DarwinInitializationSettings();

    await _localNotifications.initialize(
      settings: const InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      ),
      onDidReceiveNotificationResponse: _onLocalNotificationTap,
    );
    localNotificationsReady = true;

    // A tap on a local notification while the app was not running (for
    // example one shown by the background sync task) launches the app; the
    // tap handler above never sees it, so it is read here.
    final launch = await _localNotifications.getNotificationAppLaunchDetails();
    final response = launch?.notificationResponse;
    if ((launch?.didNotificationLaunchApp ?? false) && response != null) {
      Log.d('PushNotificationService: app launched from a local notification');
      _onLocalNotificationTap(response);
    }
  }

  void _handleForegroundMessage(RemoteMessage message) {
    Log.d(
      'PushNotificationService: foreground message id=${message.messageId}',
    );
    final payload = pushPayloadFromMessage(message);
    _foregroundController.add(payload);

    // Android shows nothing for a push while the app is open, so it is shown
    // here. iOS shows it itself, as initialize() asked it to.
    if (defaultTargetPlatform == TargetPlatform.android) {
      _showLocalNotification(message);
    }
  }

  void _emitTapPayload(PushPayload payload) {
    if (_tapController.hasListener) {
      _tapController.add(payload);
    } else {
      _initialPayload = payload;
      _initialPayloadDelivered = false;
    }
  }

  void _handleNotificationTap(RemoteMessage message) {
    Log.d(
      'PushNotificationService: notification tapped id=${message.messageId}',
    );
    final payload = pushPayloadFromMessage(message);
    _emitTapPayload(payload);
  }

  void _onLocalNotificationTap(NotificationResponse response) {
    // Payload is the JSON deep_link string stored when showing the local notification.
    final deepLink = DeepLinkPolicy.standard.sanitize(response.payload);
    if (deepLink != null) {
      _emitTapPayload(
        PushPayload(title: '', body: '', deepLink: deepLink),
      );
    }
  }

  Future<void> _showLocalNotification(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null) return;

    await _localNotifications.show(
      id: message.hashCode,
      title: notification.title,
      body: notification.body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _kDefaultChannel.id,
          _kDefaultChannel.name,
          channelDescription: _kDefaultChannel.description,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/launcher_icon',
        ),
      ),
      payload: message.data['deep_link'] as String?,
    );
  }

  Future<void> _fetchToken() async {
    if (!_enabled || _messaging == null) return;
    try {
      _fcmToken = await _messaging.getToken().timeout(
        const Duration(seconds: 10),
        onTimeout: () {
          Log.d('PushNotificationService: getToken() timed out');
          return null;
        },
      );
    } on Object catch (e) {
      Log.e('PushNotificationService: getToken() failed', error: e);
    }
  }

  /// Call this on logout to unsubscribe from push notifications.
  Future<void> dispose() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
    if (_enabled && _messaging != null) {
      await _messaging.deleteToken();
    }
    await _tapController.close();
    await _foregroundController.close();
    Log.d('PushNotificationService: disposed');
  }
}
