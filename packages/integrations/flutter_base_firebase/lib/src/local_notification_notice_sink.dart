import 'package:flutter/foundation.dart';
import 'package:flutter_base_core/services/deep_link_policy.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_base_core/network/outbox_notice.dart';
import 'package:flutter_base_firebase/src/firebase_push_notification_service.dart';

/// Shows notices as local notifications. Works in the background task's
/// headless isolate too, because that isolate registers plugins.
///
/// A tap reaches `FirebasePushNotificationService`, which routes the payload through
/// [DeepLinkPolicy] like any other notification tap.
class LocalNotificationNoticeSink implements IOutboxNoticeSink {
  LocalNotificationNoticeSink([@visibleForTesting FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _ready = false;

  static const channel = AndroidNotificationChannel(
    'outbox_delivery',
    'Background sync',
    description: 'Tells you when work saved offline has been sent.',
  );

  Future<void> _init() async {
    if (_ready) return;
    // In the app, PushNotificationService already initialized the plugin
    // with its tap handler; initializing again would drop that handler.
    // In the background task nothing has, so it is done here.
    if (!FirebasePushNotificationService.localNotificationsReady) {
      await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/launcher_icon'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
          ),
        ),
      );
    }
    await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);
    _ready = true;
  }

  @override
  Future<void> show(OutboxNotice notice) async {
    try {
      await _init();
      await _plugin.show(
        id: notice.hashCode & 0x7fffffff,
        title: notice.title,
        body: notice.body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            channel.id,
            channel.name,
            channelDescription: channel.description,
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        payload: DeepLinkPolicy.standard.sanitize(notice.deepLink),
      );
    } on Object catch (e) {
      // No permission, no plugin (tests), or the OS refused: the write was
      // still delivered.
      Log.w('OutboxNotice: could not show "${notice.title}": $e');
    }
  }
}
