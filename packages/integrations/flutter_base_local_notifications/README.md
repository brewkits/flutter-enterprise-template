# flutter_base_local_notifications

Local notifications for flutter_base apps that have no push provider:

- The outbox's **delivery notices** (ADR-013) show as notifications, from
  the app and from the background sync.
- **A tap opens the notice's deep link**, checked by `DeepLinkPolicy`. When
  the user is signed out, the router keeps the link until after the login.
  A tap that launched the app is not lost.
- **Notification permission:** Android 13+ and iOS ask the user;
  `IPushNotificationService.requestPermission()` asks at the moment the
  app chooses.

Nothing leaves the device, so the integration declares no consent
purposes.

## Use

```dart
final extensions = AppExtensions(
  integrations: const [LocalNotificationsIntegration()],
  // Integrations also run in the background sync's isolate, so the app
  // has its own entry point with the same extensions:
  backgroundSync: myBackgroundSync,
);

@pragma('vm:entry-point')
Future<bool> myBackgroundSync(Map<String, dynamic>? input) =>
    runFlutterBaseBackgroundSync(input, extensions: extensions);
```

Native setup:

- **Android:** `POST_NOTIFICATIONS` in the manifest. If the launcher icon is
  not `@mipmap/ic_launcher`, pass `androidIcon`.
- **iOS:** `UNUserNotificationCenter.current().delegate = self` in
  `AppDelegate`.

`examples/demo_app` uses it for Quầy's "shift sent" notice.

Do not add it next to `FirebaseIntegration(push: true)`, which already
includes local notifications: both would register the same services.
