import 'dart:convert';

import 'package:core_domain/services/i_app_integrity_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_base_core/app/core_global.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_security/flutter_base_security.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

class _Env extends Fake implements IEnvironment {
  _Env(this.flavor);

  @override
  final Flavor flavor;
  @override
  String get raspAndroidPackageName => 'com.example.app';
  @override
  String get raspAndroidCertHashes => 'YWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWE=, YmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmI=';
  @override
  String get raspIosBundleIds => 'com.example.app';
  @override
  String get raspIosTeamId => 'TEAM';
  @override
  String get raspWatcherMail => 'security@example.com';
}

/// The codes the native side of freeRASP sends (its `ThreatX.fromInt`).
const _codes = {
  'debugger': 1268968002,
  'hooking': 209533833,
  'app_integrity': 1115787534,
  'obfuscation': 1001443554,
  'device_binding': 1806586319,
  'privileged_access': 44506749,
};
const _simulator = 477190884;
const _passcode = 1293399086;
const _unofficialStore = 629780916;

void main() {
  final messenger = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const methods = MethodChannel('talsec.app/freerasp/methods');
  const events = EventChannel('talsec.app/freerasp/events');

  late MockStreamHandlerEventSink native;
  late List<MethodCall> calls;
  late int ended;

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    environment = _Env(Flavor.production);
    calls = [];
    ended = 0;
    messenger
      ..setMockMethodCallHandler(methods, (call) async {
        calls.add(call);
        return null;
      })
      ..setMockStreamHandler(events, MockStreamHandler.inline(onListen: (_, sink) => native = sink));
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger
      ..setMockMethodCallHandler(methods, null)
      ..setMockStreamHandler(events, null);
  });

  Future<AppSecurityService> started() async {
    final service = AppSecurityService(enabled: true, terminate: () => ended++);
    await service.initialize();
    await pumpEventQueue();
    return service;
  }

  test('freeRASP starts with the certificates and bundle of this app', () async {
    await started();
    final config = jsonDecode((calls.single.arguments as Map)['config'] as String) as Map<String, dynamic>;
    expect(config['isProd'], isTrue);
    expect((config['androidConfig'] as Map)['signingCertHashes'], [
      'YWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWE=',
      'YmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmI=',
    ]);
    expect((config['iosConfig'] as Map)['teamId'], 'TEAM');
  });

  for (final MapEntry(key: threat, value: code) in _codes.entries) {
    test('$threat ends the app and is remembered', () async {
      final service = await started();
      native.success(code);
      await pumpEventQueue();
      expect(service.detectedThreats, {threat});
      expect(ended, 1);
    });
  }

  test('a missing passcode or another store is only a warning', () async {
    final service = await started();
    native
      ..success(_passcode)
      ..success(_unofficialStore);
    await pumpEventQueue();
    expect(service.detectedThreats, isEmpty);
    expect(ended, 0);
  });

  test('an emulator ends a production app, not a staging one', () async {
    environment = _Env(Flavor.staging);
    await started();
    native.success(_simulator);
    await pumpEventQueue();
    expect(ended, 0);

    environment = _Env(Flavor.production);
    await started();
    native.success(_simulator);
    await pumpEventQueue();
    expect(ended, 1);
  });

  test('a native failure to start does not crash the app', () async {
    messenger.setMockMethodCallHandler(methods, (_) async => throw PlatformException(code: 'boom'));
    await started();
    expect(ended, 0);
  });

  test('a build without ENABLE_RASP starts nothing', () async {
    await AppSecurityService().initialize();
    expect(calls, isEmpty);
  });

  test("the base's integrity check answers from the threats seen", () async {
    final di = GetIt.asNewInstance();
    final service = AppSecurityService(enabled: true, terminate: () {});
    di.registerSingleton(service);
    const integration = SecurityIntegration();
    await integration.registerDependencies(di);
    await integration.onStarted(di);
    await pumpEventQueue();
    final integrity = di<IAppIntegrityService>();
    expect(await integrity.performFullIntegrityCheck(), isTrue);
    expect(await integrity.generateAttestationToken('n'), isNull);

    native.success(_codes['hooking']);
    await pumpEventQueue();
    expect(await integrity.isEnvironmentSafe(), isFalse);
  });
}
