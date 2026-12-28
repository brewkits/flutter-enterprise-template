import 'package:flutter_base_testing/flutter_base_testing.dart';
import 'package:core_global_states/consent_cubit.dart';
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_base_runtime/bootstrap/startup_permissions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('StartupPermissionPrompter', () {
    test('waits for the foreground, then asks for tracking, then notifications', () async {
      final calls = <String>[];
      final foreground = Completer<void>();

      final prompter = StartupPermissionPrompter(
        waitUntilForeground: () {
          calls.add('wait');
          return foreground.future;
        },
        requestTracking: () async => calls.add('tracking'),
        requestNotifications: () async {
          calls.add('notifications');
          return true;
        },
      );

      final run = prompter.run();
      await pumpEventQueue();
      expect(calls, ['wait'], reason: 'no dialog before the app is in the foreground');

      foreground.complete();
      await run;
      expect(calls, ['wait', 'tracking', 'notifications']);
    });

    test('shows the consent sheet first, and skips tracking after a no to analytics', () async {
      final calls = <String>[];
      var analyticsRefused = false;
      final prompter = StartupPermissionPrompter(
        waitUntilForeground: () async {},
        askConsent: () async {
          calls.add('consent');
          analyticsRefused = true;
        },
        trackingAllowed: () => !analyticsRefused,
        requestTracking: () async => calls.add('tracking'),
        requestNotifications: () async {
          calls.add('notifications');
          return true;
        },
      );
      await prompter.run();
      expect(calls, ['consent', 'notifications']);
    });

    test('asks only once per process', () async {
      var trackingCalls = 0;
      var notificationCalls = 0;
      final prompter = StartupPermissionPrompter(
        waitUntilForeground: () async {},
        requestTracking: () async => trackingCalls++,
        requestNotifications: () async {
          notificationCalls++;
          return true;
        },
      );

      await Future.wait([prompter.run(), prompter.run()]);
      await prompter.run();

      expect(trackingCalls, 1);
      expect(notificationCalls, 1);
    });

    test('a failed tracking request still asks for notifications and never throws', () async {
      var notificationCalls = 0;
      final prompter = StartupPermissionPrompter(
        waitUntilForeground: () async => throw StateError('no binding'),
        requestTracking: () async => throw Exception('ATT unavailable'),
        requestNotifications: () async {
          notificationCalls++;
          return false;
        },
      );

      await expectLater(prompter.run(), completes);
      expect(notificationCalls, 1);
    });
  });

  group('waitUntilAppResumed', () {
    testWidgets('completes at once when the app is resumed', (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      var done = false;
      unawaited(waitUntilAppResumed().then((_) => done = true));
      await tester.pump();
      expect(done, isTrue);
    });

    testWidgets('waits while the app is inactive and completes on resume', (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);

      var done = false;
      unawaited(waitUntilAppResumed().then((_) => done = true));
      await tester.pump();
      expect(done, isFalse);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(done, isTrue);
    });
  });

  group('shouldAskForTracking', () {
    test('an app that does not track never asks (iOS terminates an app without the usage text)', () {
      expect(shouldAskForTracking(requestsTracking: false), isFalse);
    });

    test('an app that tracks asks, unless the user said no to analytics', () async {
      expect(shouldAskForTracking(requestsTracking: true), isTrue);
      final consent = ConsentCubit(InMemoryLocalStorage())
        ..configure(purposes: const {ConsentPurpose.analytics}, mode: ConsentMode.askFirst);
      addTearDown(consent.close);
      await consent.load();
      expect(shouldAskForTracking(requestsTracking: true, consent: consent), isTrue, reason: 'not answered yet');
      await consent.choose({ConsentPurpose.analytics: false});
      expect(shouldAskForTracking(requestsTracking: true, consent: consent), isFalse);
    });
  });
}
