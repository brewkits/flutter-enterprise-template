import 'dart:async';

import 'package:core_domain/domain/feature_flag.dart';
import 'package:core_domain/storage/storage_key.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_performance/firebase_performance.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter_base_core/app/core_global.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_core/logger/log_level.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:flutter_base_firebase/src/crashlytics_log_tree.dart';
import 'package:flutter_base_firebase/src/firebase_analytics_service.dart';
import 'package:flutter_base_firebase/src/firebase_feature_toggle_service.dart';
import 'package:flutter_base_firebase/src/firebase_performance_service.dart';
import 'package:flutter_base_testing/flutter_base_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Analytics extends Mock implements FirebaseAnalytics {}

class _Performance extends Mock implements FirebasePerformance {}

class _Trace extends Mock implements Trace {}

class _Crashlytics extends Mock implements FirebaseCrashlytics {}

class _RemoteConfig extends Mock implements FirebaseRemoteConfig {}

class _Sink extends Mock implements LogSink {}

class _Env extends Fake implements IEnvironment {
  _Env(this.flavor);

  @override
  final Flavor flavor;
}

void main() {
  const flag = FeatureFlag.enableNewOnboarding;

  group('analytics', () {
    late _Analytics firebase;
    late FirebaseAnalyticsService service;

    setUp(() {
      firebase = _Analytics();
      service = FirebaseAnalyticsService(firebase);
      when(() => firebase.logEvent(name: any(named: 'name'), parameters: any(named: 'parameters')))
          .thenAnswer((_) async {});
      when(() => firebase.logScreenView(screenName: any(named: 'screenName'), screenClass: any(named: 'screenClass')))
          .thenAnswer((_) async {});
      when(() => firebase.setUserId(id: any(named: 'id'))).thenAnswer((_) async {});
    });

    test('events, screens and the user reach Firebase', () async {
      await service.logEvent(name: 'order_paid', parameters: {'items': 2});
      await service.setCurrentScreen(screenName: 'orders');
      await service.setCurrentScreen(screenName: 'orders', screenClassOverride: 'OrdersPage');
      await service.setUserId('u-1');
      await service.setUserId(null);

      verify(() => firebase.logEvent(name: 'order_paid', parameters: {'items': 2})).called(1);
      verify(() => firebase.logScreenView(screenName: 'orders', screenClass: 'orders')).called(1);
      verify(() => firebase.logScreenView(screenName: 'orders', screenClass: 'OrdersPage')).called(1);
      verify(() => firebase.setUserId(id: 'u-1')).called(1);
      verify(firebase.setUserId).called(1);
    });
  });

  group('performance', () {
    test("a trace carries its attributes and metrics, and a failed stop is not the caller's problem", () async {
      final firebase = _Performance();
      final trace = _Trace();
      when(() => firebase.newTrace('checkout')).thenReturn(trace);
      when(trace.start).thenAnswer((_) async {});
      when(trace.stop).thenThrow(Exception('no network'));

      final started = FirebasePerformanceService(firebase).startTrace('checkout')
        ..putAttribute('screen', 'cart')
        ..incrementMetric('items', 3);
      await started.stop();

      verify(trace.start).called(1);
      verify(() => trace.putAttribute('screen', 'cart')).called(1);
      verify(() => trace.incrementMetric('items', 3)).called(1);
      verify(trace.stop).called(1);
    });
  });

  group('Crashlytics log tree', () {
    late _Crashlytics firebase;
    late _Sink sink;
    late CrashlyticsLogTree tree;

    setUp(() {
      registerFallbackValue(StackTrace.empty);
      firebase = _Crashlytics();
      sink = _Sink();
      tree = CrashlyticsLogTree(sink: sink, crashlytics: firebase, enabled: true);
      when(() => firebase.setCustomKey(any(), any())).thenAnswer((_) async {});
      when(() => firebase.setUserIdentifier(any())).thenAnswer((_) async {});
      when(() => firebase.recordError(any<Object>(), any(), reason: any<Object?>(named: 'reason')))
          .thenAnswer((_) async {});
    });

    String breadcrumbs() =>
        verify(() => firebase.setCustomKey('breadcrumbs', captureAny())).captured.last as String;

    test('reports warnings and errors with what led up to them; lower levels are only the trail', () {
      final cause = StateError('boom');
      tree
        ..log(LogLevel.debug, 'opened the cart')
        ..addBreadcrumb('tapped Pay');
      verifyNever(() => firebase.recordError(any<Object>(), any(), reason: any<Object?>(named: 'reason')));

      tree.log(LogLevel.error, 'payment failed', error: cause, stackTrace: StackTrace.empty);

      verify(() => firebase.recordError(cause, StackTrace.empty, reason: 'payment failed')).called(1);
      expect(breadcrumbs(), allOf(contains('opened the cart'), contains('tapped Pay'), contains('payment failed')));
      verify(() => sink.onError(cause, StackTrace.empty, message: 'payment failed')).called(1);
    });

    test('personal data is masked in the report and in the trail', () {
      tree
        ..addBreadcrumb('typed alice@example.com')
        ..log(LogLevel.warning, 'no answer for alice@example.com', error: Exception('alice@example.com unknown'));
      final cause = verify(
        () => firebase.recordError(captureAny<Object>(), any(), reason: any<Object?>(named: 'reason')),
      ).captured.single;
      expect('$cause', 'Exception: ***EMAIL*** unknown');
      tree.log(LogLevel.warning, 'again alice@example.com');

      final reason = verify(
        () => firebase.recordError(any<Object>(), any(), reason: captureAny<Object?>(named: 'reason')),
      ).captured.single as String;
      expect(reason, isNot(contains('alice@example.com')));
      expect(breadcrumbs(), isNot(contains('alice@example.com')));
    });

    test('keeps the last 50 breadcrumbs', () {
      for (var i = 0; i < 60; i++) {
        tree.addBreadcrumb('step $i.');
      }
      tree.log(LogLevel.error, 'end');
      final trail = breadcrumbs();
      expect(trail.split('\n'), hasLength(50));
      expect(trail, isNot(contains('step 10.')));
      expect(trail, contains('step 59.'));
    });

    test('a trace id of any length marks the report', () {
      for (final id in ['0123456789abcdef', 'short']) {
        runZoned(() => tree.log(LogLevel.error, 'x'), zoneValues: {#traceId: id});
        verify(() => firebase.setCustomKey('x_trace_id', id)).called(1);
      }
      verify(() => firebase.recordError(any<Object>(), any(), reason: '[trace:01234567] x')).called(1);
      verify(() => firebase.recordError(any<Object>(), any(), reason: '[trace:short] x')).called(1);
    });

    test('knows the screen, and the user only by a prefix', () {
      tree
        ..setScreen('CartPage')
        ..setUserId('user-12345')
        ..setUserId(null);
      verify(() => firebase.setCustomKey('current_screen', 'CartPage')).called(1);
      verify(() => firebase.setUserIdentifier('user***')).called(1);
      verify(() => firebase.setUserIdentifier('')).called(1);
    });

    test('is silent in a debug build', () {
      CrashlyticsLogTree(crashlytics: firebase)
        ..log(LogLevel.error, 'x')
        ..setScreen('s')
        ..setUserId('user-1');
      verifyZeroInteractions(firebase);
    });
  });

  group('feature flags from Remote Config', () {
    late _RemoteConfig config;
    late InMemoryLocalStorage storage;
    late StreamController<RemoteConfigUpdate> updates;
    late FirebaseRemoteConfigToggleService flags;
    late bool remote;

    setUp(() {
      registerFallbackValue(
        RemoteConfigSettings(fetchTimeout: Duration.zero, minimumFetchInterval: Duration.zero),
      );
      environment = _Env(Flavor.staging);
      config = _RemoteConfig();
      storage = InMemoryLocalStorage();
      updates = StreamController<RemoteConfigUpdate>.broadcast();
      addTearDown(updates.close);
      remote = false;
      when(() => config.setConfigSettings(any())).thenAnswer((_) async {});
      when(() => config.setDefaults(any())).thenAnswer((_) async {});
      when(() => config.onConfigUpdated).thenAnswer((_) => updates.stream);
      when(() => config.getBool(any())).thenAnswer((_) => remote);
      when(config.activate).thenAnswer((_) async => true);
      flags = FirebaseRemoteConfigToggleService(storage, config);
    });

    test('a published change reaches listeners with its new value', () async {
      await flags.init();
      // The config answers with the old value until it is activated.
      when(config.activate).thenAnswer((_) async => remote = true);
      final seen = <bool>[];
      flags.onFlagChanged(flag).listen(seen.add);

      updates.add(RemoteConfigUpdate({flag.remoteKey}));
      await pumpEventQueue();

      expect(seen, [true]);
      expect(flags.isEnabled(flag), isTrue);
    });

    test('an update that cannot be activated, or a broken connection, changes nothing', () async {
      await flags.init();
      when(config.activate).thenThrow(Exception('offline'));
      final seen = <bool>[];
      flags.onFlagChanged(flag).listen(seen.add);
      updates
        ..add(RemoteConfigUpdate({flag.remoteKey}))
        ..addError(Exception('stream lost'));
      await pumpEventQueue();
      expect(seen, isEmpty);
    });

    test('a QA override wins over the server, survives a restart, and can be cleared', () async {
      await flags.init();
      final seen = <bool>[];
      flags.onFlagChanged(flag).listen(seen.add);
      await flags.setLocalOverride(flag, value: true);
      updates.add(RemoteConfigUpdate({flag.remoteKey}));
      await pumpEventQueue();
      expect(seen, [true, true], reason: 'the server says false, the override still holds');

      final restarted = FirebaseRemoteConfigToggleService(storage, config);
      await restarted.init();
      expect(restarted.isEnabled(flag), isTrue);
      expect(restarted.getLocalOverride(flag), isTrue);
      await restarted.clearLocalOverride(flag);
      expect(restarted.isEnabled(flag), isFalse);

      await flags.clearAllLocalOverrides();
      expect(flags.getLocalOverride(flag), isNull);
      await pumpEventQueue();
      expect(seen.last, isFalse);
    });

    test('production has no overrides, even stored ones', () async {
      await flags.setLocalOverride(flag, value: true);
      environment = _Env(Flavor.production);
      final production = FirebaseRemoteConfigToggleService(storage, config);
      await production.init();
      await production.setLocalOverride(flag, value: true);
      expect(production.isEnabled(flag), isFalse);
    });

    test('unreadable stored overrides do not stop the app', () async {
      for (final stored in ['not json', '[1]', '{"a": "yes"}']) {
        await storage.write(StorageKey.debugFlagOverrides, stored);
        await FirebaseRemoteConfigToggleService(storage, config).init();
      }
    });

    test('JSON values: an object, or empty for anything else', () {
      for (final (raw, expected) in [
        ('{"a":1}', {'a': 1}),
        ('', <String, dynamic>{}),
        ('[1,2]', <String, dynamic>{}),
        ('{oops', <String, dynamic>{}),
      ]) {
        when(() => config.getString('k')).thenReturn(raw);
        expect(flags.getJsonConfig('k'), expected, reason: raw);
        expect(flags.getString('k'), raw);
      }
    });

    test('a failed fetch keeps the values there are', () async {
      when(config.fetchAndActivate).thenThrow(Exception('offline'));
      await flags.fetchAndActivate();
      expect(flags.isEnabled(flag), isFalse);
      when(config.fetchAndActivate).thenAnswer((_) async => true);
      await flags.fetchAndActivate();
    });
  });
}
