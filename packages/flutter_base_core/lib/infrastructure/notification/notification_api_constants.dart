/// API endpoints related to Notifications and FCM.
class NotificationApiConstants {
  NotificationApiConstants._();

  // FCM tokens
  static const String fcmTokensPath = '/v1/fcm_tokens';

  static String deleteFcmTokenPath(int id) => '/v1/fcm_tokens/$id';
}
