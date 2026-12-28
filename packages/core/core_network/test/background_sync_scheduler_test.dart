import 'package:core_network/background_sync_scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:native_workmanager/native_workmanager.dart';

@pragma('vm:entry-point')
Future<bool> _testCallback(Map<String, dynamic>? input) async => true;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('dev.brewkits/native_workmanager');
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    NativeWorkManager.resetInitializedState();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
    NativeWorkManager.resetInitializedState();
  });

  test(
    'initialize registers plugins in the background engine, '
    'which the outbox worker needs for storage and connectivity',
    () async {
      await BackgroundSyncScheduler.initialize(_testCallback);

      final init = calls.firstWhere((c) => c.method == 'initialize');
      final args = Map<String, dynamic>.from(init.arguments as Map);
      expect(args['registerPlugins'], isTrue);
      expect(args['callbackHandle'], isA<int>(), reason: 'native code cannot start the background engine without it');
    },
  );

  test('queues a repeating sync, one right away, and can stop repeating', () async {
    await BackgroundSyncScheduler.initialize(_testCallback);
    calls.clear();
    await BackgroundSyncScheduler.registerPeriodicSync();
    await BackgroundSyncScheduler.triggerImmediateSync();
    await BackgroundSyncScheduler.cancelPeriodicSync();
    expect(calls.map((c) => c.method), ['enqueue', 'enqueue', 'cancel']);
    for (final call in calls.take(2)) {
      expect('${call.arguments}', contains('requiresNetwork: true'));
    }
    expect('${calls.first.arguments}', contains('periodic_outbox_sync'));
    expect('${calls.last.arguments}', contains('periodic_outbox_sync'));
  });
}
