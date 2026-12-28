import 'package:flutter_base_core/network/outbox_notice.dart';
import 'package:flutter_base_local_notifications/flutter_base_local_notifications.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Plugin extends Mock implements FlutterLocalNotificationsPlugin {}

void main() {
  setUpAll(() {
    registerFallbackValue(const InitializationSettings());
    registerFallbackValue(const NotificationDetails());
  });

  late _Plugin plugin;
  late LocalNotifications notifications;
  DidReceiveNotificationResponseCallback? tapHandler;
  var initializations = 0;

  setUp(() {
    plugin = _Plugin();
    initializations = 0;
    tapHandler = null;
    when(
      () => plugin.initialize(
        settings: any(named: 'settings'),
        onDidReceiveNotificationResponse: any(named: 'onDidReceiveNotificationResponse'),
      ),
    ).thenAnswer((i) async {
      initializations++;
      tapHandler = i.namedArguments[#onDidReceiveNotificationResponse] as DidReceiveNotificationResponseCallback?;
      return true;
    });
    when(() => plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()).thenReturn(null);
    when(() => plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()).thenReturn(null);
    when(plugin.getNotificationAppLaunchDetails).thenAnswer((_) async => null);
    when(
      () => plugin.show(
        id: any(named: 'id'),
        title: any(named: 'title'),
        body: any(named: 'body'),
        notificationDetails: any(named: 'notificationDetails'),
        payload: any(named: 'payload'),
      ),
    ).thenAnswer((_) async {});
    notifications = LocalNotifications(plugin: plugin);
  });

  NotificationResponse tap(String? payload) =>
      NotificationResponse(notificationResponseType: NotificationResponseType.selectedNotification, payload: payload);

  test('a tap opens its deep link; a link the policy refuses goes nowhere', () async {
    final service = LocalPushNotificationService(notifications);
    await service.initialize();
    final links = <String?>[];
    service.onNotificationTap.listen((p) => links.add(p.deepLink));

    tapHandler!(tap('/quay/shift/s-1'));
    tapHandler!(tap('/debug-override'));
    tapHandler!(tap('https://evil.example/x'));
    await pumpEventQueue();

    expect(links, ['/quay/shift/s-1']);
  });

  test('the tap that launched the app is replayed to the first listener', () async {
    when(plugin.getNotificationAppLaunchDetails).thenAnswer(
      (_) async => NotificationAppLaunchDetails(true, notificationResponse: tap('/quay/shift/s-2')),
    );
    final service = LocalPushNotificationService(notifications);
    await service.initialize();

    final links = <String?>[];
    service.onNotificationTap.listen((p) => links.add(p.deepLink));
    await pumpEventQueue();

    expect(links, ['/quay/shift/s-2']);
  });

  test('a notice shows with its deep link; a refused link is not even stored', () async {
    final sink = LocalNoticeSink(notifications);
    await sink.show(const OutboxNotice(title: 'Shift sent', body: 'Tap to see it', deepLink: '/quay/shift/s-3'));
    await sink.show(const OutboxNotice(title: 'Bad', body: '', deepLink: '/federated/x'));

    final payloads = verify(
      () => plugin.show(
        id: any(named: 'id'),
        title: any(named: 'title'),
        body: any(named: 'body'),
        notificationDetails: any(named: 'notificationDetails'),
        payload: captureAny(named: 'payload'),
      ),
    ).captured;
    expect(payloads, ['/quay/shift/s-3', null]);
  });

  test('the plugin is initialized once, and taps still arrive if a notice showed first', () async {
    await LocalNoticeSink(notifications).show(const OutboxNotice(title: 't', body: 'b'));
    final service = LocalPushNotificationService(notifications);
    await service.initialize();
    final links = <String?>[];
    service.onNotificationTap.listen((p) => links.add(p.deepLink));

    tapHandler!(tap('/quay'));
    await pumpEventQueue();

    expect(initializations, 1, reason: 'a second initialize would replace the tap handler');
    expect(links, ['/quay']);
  });

  test('a notice that cannot be shown is logged, not thrown', () async {
    when(
      () => plugin.show(
        id: any(named: 'id'),
        title: any(named: 'title'),
        body: any(named: 'body'),
        notificationDetails: any(named: 'notificationDetails'),
        payload: any(named: 'payload'),
      ),
    ).thenThrow(Exception('no permission'));
    await LocalNoticeSink(notifications).show(const OutboxNotice(title: 't', body: 'b'));
  });
}
