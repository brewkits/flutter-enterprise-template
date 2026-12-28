import 'package:flutter_base_core/network/background_sync_scheduler.dart';
import 'package:flutter_base_core/services/push_notification_service.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:injectable/injectable.dart';

/// What the counter asks of the OS when a shift is closed with writes still
/// waiting: permission to tell the cashier when they went out, and a
/// background run soon, so they go out even if the app is closed.
///
/// Neither is guaranteed. iOS decides when (and whether) a background task
/// runs; Android runs it once the network is back. Opening the app again
/// always sends them.
@lazySingleton
class BackgroundDelivery {
  BackgroundDelivery(this._push);

  final IPushNotificationService _push;

  Future<void> askToNotify() async {
    try {
      await _push.requestPermission();
    } on Object catch (e) {
      Log.w('Quầy: notification permission not asked: $e');
    }
  }

  Future<void> scheduleSoon() async {
    try {
      await BackgroundSyncScheduler.triggerImmediateSync();
    } on Object catch (e) {
      Log.w('Quầy: background delivery not scheduled: $e');
    }
  }
}
