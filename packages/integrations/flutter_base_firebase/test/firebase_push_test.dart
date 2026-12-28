import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_messaging_platform_interface/firebase_messaging_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_base_core/network/outbox_notice.dart';
import 'package:flutter_base_firebase/src/firebase_push_notification_service.dart';
import 'package:flutter_base_firebase/src/local_notification_notice_sink.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Messaging extends Mock implements FirebaseMessaging {}

class _Settings extends Mock implements NotificationSettings {}

class _Plugin extends Mock implements FlutterLocalNotificationsPlugin {}

class _AndroidPlugin extends Mock implements AndroidFlutterLocalNotificationsPlugin {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Messaging messaging;
  late _Plugin plugin;
  late _AndroidPlugin android;
  late StreamController<String> tokens;
  late FirebasePushNotificationService push;
  DidReceiveNotificationResponseCallback? localTap;

  RemoteMessage message(String? link, {String title = 'Order ready'}) => RemoteMessage(
    notification: RemoteNotification(title: title, body: 'Table 4'),
    data: {'deep_link': ?link},
  );

  setUpAll(() {
    registerFallbackValue(const InitializationSettings());
    registerFallbackValue(const NotificationDetails());
    registerFallbackValue(const AndroidNotificationChannel('id', 'name'));
  });

  setUp(() {
    // The handler for pushes in the background is registered natively.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/firebase_messaging'),
      (_) async => null,
    );
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    FirebasePushNotificationService.localNotificationsReady = false;
    messaging = _Messaging();
    plugin = _Plugin();
    android = _AndroidPlugin();
    tokens = StreamController<String>.broadcast();
    localTap = null;
    when(messaging.getInitialMessage).thenAnswer((_) async => null);
    when(messaging.getToken).thenAnswer((_) => Future<String?>.value('token-1'));
    when(messaging.deleteToken).thenAnswer((_) async {});
    when(() => messaging.onTokenRefresh).thenAnswer((_) => tokens.stream);
    when(
      () => messaging.setForegroundNotificationPresentationOptions(
        alert: any(named: 'alert'),
        badge: any(named: 'badge'),
        sound: any(named: 'sound'),
      ),
    ).thenAnswer((_) async {});
    when(
      () => plugin.initialize(
        settings: any(named: 'settings'),
        onDidReceiveNotificationResponse: any(named: 'onDidReceiveNotificationResponse'),
      ),
    ).thenAnswer((i) async {
      localTap = i.namedArguments[#onDidReceiveNotificationResponse] as DidReceiveNotificationResponseCallback?;
      return true;
    });
    when(plugin.getNotificationAppLaunchDetails).thenAnswer((_) async => null);
    when(() => plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>())
        .thenReturn(android);
    when(() => android.createNotificationChannel(any())).thenAnswer((_) async {});
    when(
      () => plugin.show(
        id: any(named: 'id'),
        title: any(named: 'title'),
        body: any(named: 'body'),
        notificationDetails: any(named: 'notificationDetails'),
        payload: any(named: 'payload'),
      ),
    ).thenAnswer((_) async {});
    push = FirebasePushNotificationService(messaging: messaging, localNotifications: plugin);
  });

  tearDown(() async {
    debugDefaultTargetPlatformOverride = null;
    await push.dispose();
    await tokens.close();
  });

  VerificationResult shown() => verify(
    () => plugin.show(
      id: any(named: 'id'),
      title: captureAny(named: 'title'),
      body: any(named: 'body'),
      notificationDetails: any(named: 'notificationDetails'),
      payload: captureAny(named: 'payload'),
    ),
  );

  test('the token is known after start and follows refreshes', () async {
    await push.initialize();
    expect(push.fcmToken, 'token-1');
    tokens.add('token-2');
    await pumpEventQueue();
    expect(push.fcmToken, 'token-2');
  });

  test('no token (no network, no Play services) does not stop the start', () async {
    when(messaging.getToken).thenThrow(Exception('SERVICE_NOT_AVAILABLE'));
    await push.initialize();
    expect(push.fcmToken, isNull);
  });

  test('a push while the app is open: Android shows it here, iOS is asked to show it', () async {
    await push.initialize();
    verify(() => messaging.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true))
        .called(1);
    final seen = <String>[];
    push.onForegroundMessage.listen((p) => seen.add('${p.title} ${p.body} ${p.deepLink}'));

    FirebaseMessagingPlatform.onMessage.add(message('/orders/4'));
    await pumpEventQueue();
    expect(seen, ['Order ready Table 4 /orders/4']);
    expect(shown().captured, ['Order ready', '/orders/4']);

    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    FirebaseMessagingPlatform.onMessage.add(message('/orders/5'));
    await pumpEventQueue();
    expect(seen, hasLength(2));
    verifyNever(
      () => plugin.show(
        id: any(named: 'id'),
        title: any(named: 'title'),
        body: any(named: 'body'),
        notificationDetails: any(named: 'notificationDetails'),
        payload: any(named: 'payload'),
      ),
    );
  });

  test('taps carry the link when the policy allows it', () async {
    await push.initialize();
    final links = <String?>[];
    push.onNotificationTap.listen((p) => links.add(p.deepLink));

    FirebaseMessagingPlatform.onMessageOpenedApp
      ..add(message('/orders/4'))
      ..add(message('https://evil.example'))
      ..add(message(null));
    await pumpEventQueue();
    NotificationResponse tap(String payload) => NotificationResponse(
      notificationResponseType: NotificationResponseType.selectedNotification,
      payload: payload,
    );
    localTap!(tap('/orders/9'));
    localTap!(tap('/debug-override'));
    await pumpEventQueue();

    expect(links, ['/orders/4', null, null, '/orders/9']);
  });

  test('the push that launched the app waits for the first listener, and is given once', () async {
    when(messaging.getInitialMessage).thenAnswer((_) async => message('/orders/7'));
    await push.initialize();
    final first = <String?>[];
    final sub = push.onNotificationTap.listen((p) => first.add(p.deepLink));
    await pumpEventQueue();
    await sub.cancel();
    final second = <String?>[];
    push.onNotificationTap.listen((p) => second.add(p.deepLink));
    await pumpEventQueue();
    expect(first, ['/orders/7']);
    expect(second, isEmpty);
  });

  test('a local notification that launched the app opens its link', () async {
    when(plugin.getNotificationAppLaunchDetails).thenAnswer(
      (_) async => const NotificationAppLaunchDetails(
        true,
        notificationResponse: NotificationResponse(
          notificationResponseType: NotificationResponseType.selectedNotification,
          payload: '/orders/8',
        ),
      ),
    );
    await push.initialize();
    expect((await push.onNotificationTap.first).deepLink, '/orders/8');
  });

  test('permission: granted and provisional count, denied does not', () async {
    for (final (status, granted) in [
      (AuthorizationStatus.authorized, true),
      (AuthorizationStatus.provisional, true),
      (AuthorizationStatus.denied, false),
    ]) {
      final settings = _Settings();
      when(() => settings.authorizationStatus).thenReturn(status);
      when(messaging.requestPermission).thenAnswer((_) async => settings);
      expect(await push.requestPermission(), granted, reason: status.name);
    }
  });

  group('delivery notices', () {
    const notice = OutboxNotice(title: 'Sent', body: 'Order 4', deepLink: '/orders/4');

    test('in the app they leave the tap handler alone; in the background task they initialize the plugin', () async {
      await push.initialize();
      clearInteractions(plugin);
      await LocalNotificationNoticeSink(plugin).show(notice);
      verifyNever(() => plugin.initialize(settings: any(named: 'settings')));
      expect(shown().captured, ['Sent', '/orders/4']);

      FirebasePushNotificationService.localNotificationsReady = false;
      final sink = LocalNotificationNoticeSink(plugin);
      await sink.show(notice);
      await sink.show(const OutboxNotice(title: 'Bad', body: '', deepLink: '//evil'));
      verify(() => plugin.initialize(settings: any(named: 'settings'))).called(1);
      expect(shown().captured, ['Sent', '/orders/4', 'Bad', null]);
    });

    test('a refused notification is not an error', () async {
      when(() => android.createNotificationChannel(any())).thenThrow(Exception('no permission'));
      await LocalNotificationNoticeSink(plugin).show(notice);
    });
  });
}
