import 'package:flutter_base_core/network/outbox_notice.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:flutter_base_local_notifications/src/local_notifications.dart';

/// Shows outbox delivery notices (ADR-013) as local notifications, in the
/// app and in the background sync's isolate. A tap opens the notice's deep
/// link (see `LocalPushNotificationService`).
class LocalNoticeSink implements IOutboxNoticeSink {
  LocalNoticeSink(this._notifications);

  final LocalNotifications _notifications;

  @override
  Future<void> show(OutboxNotice notice) async {
    try {
      await _notifications.show(
        id: Object.hash(notice.title, notice.deepLink) & 0x7fffffff,
        title: notice.title,
        body: notice.body,
        deepLink: notice.deepLink,
      );
    } on Object catch (e) {
      // No permission, or the OS refused: the write was delivered all the same.
      Log.w('LocalNoticeSink: could not show "${notice.title}": $e');
    }
  }
}
