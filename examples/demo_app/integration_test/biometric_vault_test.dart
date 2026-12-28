import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_base_core/error/biometric_exception.dart';
import 'package:flutter_base_core/services/biometric_vault.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// The operating system's half of biometric login, which unit tests replace
/// with a fake: that a real Keystore gives the token back only after a
/// biometric check.
///
/// Somebody has to answer the prompts. `tools/test_biometrics_on_emulator.sh`
/// does, on an Android emulator: it waits for the `BIO:` lines below. On an
/// iPhone, answer them by hand. An iOS simulator does not protect Keychain
/// items, so the test cannot pass there.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the token is readable only through a biometric check', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Text('Biometric vault'))));
    final vault = SecureStorageBiometricVault();
    addTearDown(vault.delete);

    /// Tells the script what to answer, and pumps until [action] ends.
    Future<Object?> ask(String answer, Future<Object?> Function() action) async {
      // ignore: avoid_print
      print('BIO:$answer');
      Object? outcome;
      var done = false;
      unawaited(
        action().then((v) => outcome = v, onError: (Object e) => outcome = e).whenComplete(() => done = true),
      );
      for (var i = 0; i < 300 && !done; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      expect(done, isTrue, reason: 'no answer to the prompt for "$answer"');
      // ignore: avoid_print
      print('BIO:done $answer -> ${outcome.runtimeType}');
      return outcome;
    }

    Future<Object?> read() => vault.read(title: 'Read the token', cancelLabel: 'Cancel');

    await vault.delete();
    expect(await vault.read(title: 't', cancelLabel: 'c'), isNull, reason: 'empty, and no prompt');

    await ask(vault.writePrompts ? 'match' : 'none', () async {
      await vault.write('secret-token', title: 'Save the token', cancelLabel: 'Cancel');
      return null;
    }).then((outcome) => expect(outcome, isNull));

    expect(await ask('match', read), 'secret-token');
    expect(await ask('cancel', read), isA<BiometricCancelledException>());
    expect(await ask('back', read), isA<BiometricCancelledException>());
    expect(await ask('match', read), 'secret-token', reason: 'every read asks again');

    // Somebody adds their own fingerprint: the token must not open for it.
    // The script goes to Settings and back.
    // ignore: avoid_print
    print('BIO:add-finger');
    // Paused, not inactive: a closing prompt also makes the app inactive.
    for (final state in [AppLifecycleState.paused, AppLifecycleState.resumed]) {
      final deadline = DateTime.now().add(const Duration(seconds: 90));
      while (WidgetsBinding.instance.lifecycleState != state) {
        if (DateTime.now().isAfter(deadline)) fail('the script did not go to Settings and back');
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
    expect(await ask('nothing', read), anyOf(isNull, isA<BiometricEnrollmentChangedException>()));

    await vault.delete();
    expect(await vault.read(title: 't', cancelLabel: 'c'), isNull);
  }, timeout: const Timeout(Duration(minutes: 4)));
}
