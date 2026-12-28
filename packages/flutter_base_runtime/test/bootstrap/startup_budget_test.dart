import 'dart:async';
import 'dart:io';

import 'package:core_storage/local_storage/install_marker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_base_core/infrastructure/analytics/i_analytics_service.dart';
import 'package:flutter_base_core/router/app_page_route.dart';
import 'package:flutter_base_core/utils/tti_tracker.dart';
import 'package:flutter_base_runtime/app_extensions.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/whole_app.dart';

/// The most times the start may wait for the operating system, one wait after
/// another, before the first screen. Lower it when the start needs fewer.
///
/// Seconds measured on a CI machine or an emulator say nothing about a phone
/// and differ from run to run. This number does not: every `await` on a
/// plugin that could have run beside another, or after the first screen, adds
/// one here and a delay on every phone.
const _maxWaits = 8;

class _Analytics extends Fake implements IAnalyticsService {
  final events = <String, Map<String, Object>?>{};

  @override
  Future<void> logEvent({required String name, Map<String, Object>? parameters}) async => events[name] = parameters;
}

/// Answers plugin calls in rounds: all those waiting are answered together,
/// so a round is one wait, however many calls it holds.
class _Rounds {
  _Rounds(TestDefaultBinaryMessenger messenger) {
    messenger.allMessagesHandler = (channel, handler, message) {
      if (handler == null || channel.startsWith('flutter/')) return handler?.call(message);
      final answer = Completer<void>();
      final call = const StandardMethodCodec().decodeMethodCall(message);
      final key = switch (call.arguments) {
        {'key': final String key} => ' $key',
        _ => '',
      };
      _waiting.add(('${channel.split('/').last}.${call.method}$key', answer));
      return answer.future.then((_) => handler(message));
    };
  }

  final _waiting = <(String, Completer<void>)>[];
  final rounds = <List<String>>[];

  void answer() {
    if (_waiting.isEmpty) return;
    final now = List.of(_waiting);
    _waiting.clear();
    rounds.add([for (final (call, _) in now) call]);
    for (final (_, answer) in now) {
      answer.complete();
    }
  }
}

void main() {
  final app = WholeApp()..install();

  testWidgets('the first screen comes after at most $_maxWaits waits for the system, and the time is recorded', (
    tester,
  ) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    // Not the first start after the install, which on Apple systems also moves
    // the keychain items of earlier versions, once.
    final stored = <String, String>{'__keychain_accessibility_v2': '1'};
    File('${app.device.path}/${InstallMarker.markerFileName}').createSync();
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (call) async {
        final args = (call.arguments as Map?) ?? const <Object?, Object?>{};
        final key = args['key'] as String?;
        return switch (call.method) {
          'read' => stored[key],
          'write' => () {
            stored[key!] = args['value']! as String;
          }(),
          'containsKey' => stored.containsKey(key),
          'readAll' => Map.of(stored),
          'delete' => () {
            stored.remove(key);
          }(),
          _ => null,
        };
      },
    );
    FlutterSecureStoragePlatform.instance = MethodChannelFlutterSecureStorage();
    final analytics = _Analytics();
    appExtensions = AppExtensions(
      overrideDependencies: (di) async => di.registerSingleton<IAnalyticsService>(analytics),
    );
    TtiTracker.init();
    final system = _Rounds(messenger);
    addTearDown(() => messenger.allMessagesHandler = null);

    await app.start(tester);
    await app.until(tester, () {
      final shown = app.location() == AppPageRoute.login;
      if (!shown) system.answer();
      return shown;
    }, 'the login page');
    final waits = system.rounds.length;
    printOnFailure('$waits waits before the first screen:\n${system.rounds.join('\n')}');
    messenger.allMessagesHandler = null;
    system.answer();

    expect(waits, lessThanOrEqualTo(_maxWaits));
    expect(analytics.events['tti_measured'], containsPair('screen', AppPageRoute.login));
    await app.stop(tester);
  });
}
