/// Local notifications for flutter_base, without Firebase: outbox delivery
/// notices, their taps and the notification permission.
library;

import 'package:flutter_base_core/network/outbox_notice.dart';
import 'package:flutter_base_core/services/push_notification_service.dart';
import 'package:flutter_base_local_notifications/src/local_notice_sink.dart';
import 'package:flutter_base_local_notifications/src/local_notifications.dart';
import 'package:flutter_base_local_notifications/src/local_push_notification_service.dart';
import 'package:flutter_base_runtime/integration.dart';
import 'package:get_it/get_it.dart';

export 'src/local_notice_sink.dart' show LocalNoticeSink;
export 'src/local_notifications.dart' show LocalNotifications;
export 'src/local_push_notification_service.dart' show LocalPushNotificationService;

/// Adds local notifications to an app that has no push provider: the
/// outbox's delivery notices show as notifications (also from the
/// background sync), and a tap opens their deep link, kept across a login
/// if needed.
///
/// Use it instead of `FirebaseIntegration(push: true)`, which already
/// includes local notifications; the two would register the same services.
/// Its consent purposes are empty: nothing leaves the device.
class LocalNotificationsIntegration extends FlutterBaseIntegration {
  const LocalNotificationsIntegration({this.androidIcon = '@mipmap/ic_launcher'});

  /// The Android drawable of every notification.
  final String androidIcon;

  @override
  String get name => 'Local notifications';

  @override
  Future<void> registerDependencies(GetIt di) async {
    LocalNotifications.androidIcon = androidIcon;
    di
      ..registerLazySingleton<LocalNotifications>(LocalNotifications.new)
      ..registerLazySingleton<IPushNotificationService>(() => LocalPushNotificationService(di<LocalNotifications>()))
      ..registerLazySingleton<IOutboxNoticeSink>(() => LocalNoticeSink(di<LocalNotifications>()));
  }
}
