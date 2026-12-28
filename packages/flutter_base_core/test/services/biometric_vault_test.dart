import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_base_core/error/biometric_exception.dart';
import 'package:flutter_base_core/services/biometric_vault.dart';
import 'package:flutter_test/flutter_test.dart';

/// What the vault asks the storage plugin for, and how it reads its answers.
void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  late List<MethodCall> calls;
  late Future<Object?> Function(MethodCall) answer;
  final vault = SecureStorageBiometricVault();

  setUp(() {
    calls = [];
    answer = (_) async => null;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) {
      calls.add(call);
      return answer(call);
    });
  });
  tearDown(() {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  Map<Object?, Object?> options(MethodCall call) => (call.arguments as Map)['options'] as Map;

  test('Android: a strong biometric check for every use, in its own store', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await vault.write('secret', title: 'Confirm', cancelLabel: 'Hủy');

    expect(calls.map((c) => c.method), ['delete', 'write']);
    for (final call in calls) {
      expect(options(call), containsPair('enforceBiometrics', 'true'));
      expect(options(call), containsPair('requireBiometricsPerOperation', 'true'));
      expect(options(call), containsPair('biometricType', 'strongBiometricOnly'));
      expect(options(call), containsPair('storageNamespace', 'biometric_login'));
    }
    expect(options(calls.last), containsPair('biometricPromptNegativeButton', 'Hủy'));
    debugDefaultTargetPlatformOverride = null;
  });

  test('iOS: tied to the biometrics enrolled now, on this device only', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await vault.write('secret', title: 'Confirm', cancelLabel: 'Cancel');

    expect('${options(calls.last)['accessControlFlags']}', contains('biometryCurrentSet'));
    expect(options(calls.last), containsPair('accessibility', 'passcode'));
    debugDefaultTargetPlatformOverride = null;
  });

  test('platform errors become what they mean', () {
    BiometricException map(String message, [Object? details]) => SecureStorageBiometricVault.exceptionFor(
      PlatformException(code: 'Exception encountered', message: message, details: details),
    );
    for (final code in [3, 5, 10, 13]) {
      expect(map('Biometric authentication error [$code]: x'), isA<BiometricCancelledException>());
    }
    for (final code in [7, 9]) {
      expect(map('Biometric authentication error [$code]: x'), isA<BiometricLockedOutException>());
    }
    expect(map('Biometric authentication error [11]: x'), isA<BiometricEnrollmentChangedException>());
    expect(map('Key permanently invalidated'), isA<BiometricEnrollmentChangedException>());
    expect(map('BIOMETRIC_UNAVAILABLE: No biometric hardware'), isA<BiometricUnavailableException>());
    expect(map('User canceled the operation.', -128), isA<BiometricCancelledException>());
    final other = map('disk full');
    expect(other, isNot(isA<BiometricCancelledException>()));
    expect(other.message, contains('disk full'));
  });

  test('reading after the screen lock was removed: the token is lost, not out of reach', () async {
    answer = (_) async => throw PlatformException(
      code: 'x',
      message: 'BIOMETRIC_UNAVAILABLE: device has no PIN, pattern, password, or biometric enrolled.',
    );
    await expectLater(
      vault.read(title: 't', cancelLabel: 'c'),
      throwsA(isA<BiometricEnrollmentChangedException>()),
    );
    await expectLater(
      vault.write('s', title: 't', cancelLabel: 'c'),
      throwsA(isA<BiometricUnavailableException>()),
    );
    answer = (_) async => throw PlatformException(code: 'x', message: 'BIOMETRIC_UNAVAILABLE: hardware busy');
    await expectLater(
      vault.read(title: 't', cancelLabel: 'c'),
      throwsA(isA<BiometricUnavailableException>()),
    );
  });

  test('delete succeeds on a device whose biometrics are gone, and reports anything else', () async {
    answer = (_) async => throw PlatformException(code: 'x', message: 'BIOMETRIC_UNAVAILABLE: none enrolled');
    await vault.delete();
    // As Android 14 says it, with a PIN set and every fingerprint removed.
    answer = (_) async => throw PlatformException(
      code: 'Exception encountered',
      message: 'java.lang.IllegalStateException: At least one biometric must be enrolled to create keys '
          'requiring user authentication for every use',
    );
    await vault.delete();
    answer = (_) async => throw PlatformException(code: 'x', message: 'disk full');
    await expectLater(vault.delete(), throwsA(isA<PlatformException>()));
  });

  testWidgets('Android: a prompt closed with Cancel ends as cancelled, though the plugin never answers',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    answer = (_) => Completer<Object?>().future;
    Object? error;
    unawaited(vault.read(title: 't', cancelLabel: 'c').then((_) {}, onError: (Object e) => error = e));

    await tester.pump(const Duration(minutes: 1));
    expect(error, isNull, reason: 'no prompt has been closed yet');

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump(const Duration(minutes: 1));
    expect(error, isNull, reason: 'the user is still looking at the prompt');

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 3));
    expect(error, isA<BiometricCancelledException>());
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('Android: an answer that arrives just after the prompt closed counts', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final reply = Completer<Object?>();
    answer = (_) => reply.future;
    String? secret;
    unawaited(vault.read(title: 't', cancelLabel: 'c').then((v) => secret = v));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 500));
    reply.complete('secret');
    await tester.pump(const Duration(seconds: 5));
    expect(secret, 'secret');
    debugDefaultTargetPlatformOverride = null;
  });
}
