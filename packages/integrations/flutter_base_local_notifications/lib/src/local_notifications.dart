import 'dart:async';

import 'package:flutter_base_core/services/deep_link_policy.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// The one flutter_local_notifications plugin of an isolate, initialized
/// once.
///
/// The plugin keeps a single tap handler: initializing it again replaces
/// it, and taps then go nowhere. So the push service (which wants taps) and
/// the notice sink (which only shows) share this, and whichever comes first
/// initializes it. In the background isolate only the sink runs, without a
/// tap handler; a tap there launches the app, which reads it from the
/// launch details.
class LocalNotifications {
  LocalNotifications({FlutterLocalNotificationsPlugin? plugin})
    : plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin plugin;

  /// Android's channel for outbox delivery notices.
  static const channel = AndroidNotificationChannel(
    'outbox_delivery',
    'Background sync',
    description: 'Tells you when work saved offline has been sent.',
  );

  /// The Android icon of every notification. An app whose launcher icon has
  /// another name sets it before anything shows.
  static String androidIcon = '@mipmap/ic_launcher';

  Future<void>? _init;
  void Function(String deepLink)? _onTap;

  /// Initializes the plugin, once. [onTap] receives the deep link of a
  /// tapped notification, already checked by [DeepLinkPolicy]; it can only
  /// be set by the first caller.
  Future<void> ensureInitialized({void Function(String deepLink)? onTap}) {
    _onTap ??= onTap;
    return _init ??= _initialize();
  }

  Future<void> _initialize() async {
    await plugin.initialize(
      settings: InitializationSettings(
        android: AndroidInitializationSettings(androidIcon),
        // Asked for at the right moment (requestPermission), not at start.
        iOS: const DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) => _tapped(response.payload),
    );
    await plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);
  }

  void _tapped(String? payload) {
    final deepLink = DeepLinkPolicy.standard.sanitize(payload);
    if (deepLink == null) {
      if (payload != null && payload.isNotEmpty) Log.w('LocalNotifications: refused a tap to "$payload"');
      return;
    }
    _onTap?.call(deepLink);
  }

  /// The deep link of the notification whose tap launched the app, if any.
  Future<String?> launchDeepLink() async {
    final launch = await plugin.getNotificationAppLaunchDetails();
    if (!(launch?.didNotificationLaunchApp ?? false)) return null;
    return DeepLinkPolicy.standard.sanitize(launch?.notificationResponse?.payload);
  }

  /// Shows a notification whose tap opens [deepLink] (checked by
  /// [DeepLinkPolicy] here too, so a refused link is not even stored).
  Future<void> show({required int id, required String title, required String body, String? deepLink}) async {
    await ensureInitialized();
    await plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.name,
          channelDescription: channel.description,
          icon: androidIcon,
        ),
        iOS: const DarwinNotificationDetails(),
      ),
      payload: DeepLinkPolicy.standard.sanitize(deepLink),
    );
  }

  /// Asks to show notifications: Android 13+ and iOS ask the user, older
  /// Android allows them without asking.
  Future<bool> requestPermission() async {
    await ensureInitialized();
    final android = plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) return await android.requestNotificationsPermission() ?? true;
    final ios = plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) return await ios.requestPermissions(alert: true, badge: true, sound: true) ?? false;
    return false;
  }
}
