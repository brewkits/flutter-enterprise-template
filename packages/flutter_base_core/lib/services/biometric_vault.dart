import 'dart:async';

import 'package:core_domain/storage/storage_key.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_base_core/error/biometric_exception.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:injectable/injectable.dart';

/// One secret that only a biometric check can read.
///
/// The operating system enforces it, not this app: a check that merely
/// returns true can be patched out of an app, a key that the Keychain or the
/// Keystore will not use cannot.
abstract interface class BiometricVault {
  /// Whether [write] shows a prompt by itself. Where it does not, the caller
  /// asks for a check first.
  bool get writePrompts;

  /// Replaces the stored secret.
  Future<void> write(String secret, {required String title, required String cancelLabel});

  /// Prompts, and returns the secret. Null when there is none, which is also
  /// what remains after the enrolled biometrics changed.
  Future<String?> read({required String title, required String cancelLabel});

  /// Removes the secret, without a prompt.
  Future<void> delete();
}

/// - iOS: a Keychain item with `biometryCurrentSet`, on this device only.
/// - Android 9 and later: AES-GCM under a Keystore key that needs a strong
///   biometric check for every use and that Android destroys when a
///   fingerprint or face is enrolled. Older versions refuse it
///   ([BiometricUnavailableException]) and keep the password login.
@LazySingleton(as: BiometricVault)
class SecureStorageBiometricVault implements BiometricVault {
  SecureStorageBiometricVault() : _storage = const FlutterSecureStorage();

  @visibleForTesting
  SecureStorageBiometricVault.withStorage(this._storage);

  final FlutterSecureStorage _storage;

  static final String _key = StorageKey.biometricToken.key;

  /// Its own Keychain service and Android key: clearing or migrating the
  /// app's other storage must not touch an item that needs a prompt.
  static const String _namespace = 'biometric_login';

  static const _ios = IOSOptions(
    accountName: _namespace,
    accessibility: KeychainAccessibility.passcode,
    accessControlFlags: [AccessControlFlag.biometryCurrentSet],
  );

  static AndroidOptions _android({String? title, String? cancelLabel}) => AndroidOptions.biometric(
    enforceBiometrics: true,
    requireBiometricsPerOperation: true,
    biometricType: AndroidBiometricType.strongBiometricOnly,
    migrateOnAlgorithmChange: false,
    storageNamespace: _namespace,
    biometricPromptTitle: title,
    biometricPromptSubtitle: '',
    biometricPromptNegativeButton: cancelLabel,
  );

  @override
  bool get writePrompts => defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<void> write(String secret, {required String title, required String cancelLabel}) async {
    // Updating an existing protected item would prompt for the old one.
    await delete();
    await _prompting(
      () => _storage.write(
        key: _key,
        value: secret,
        iOptions: _ios,
        aOptions: _android(title: title, cancelLabel: cancelLabel),
      ),
    );
  }

  @override
  Future<String?> read({required String title, required String cancelLabel}) async {
    try {
      return await _prompting(
        () => _storage.read(
          key: _key,
          iOptions: _ios,
          aOptions: _android(title: title, cancelLabel: cancelLabel),
        ),
      );
    } on BiometricUnavailableException catch (e) {
      // The screen lock or the last fingerprint was removed, which destroys
      // the key: whatever was stored is lost, not just out of reach.
      if (!e.message.contains('enrolled')) rethrow;
      throw BiometricEnrollmentChangedException(e.message);
    }
  }

  @override
  Future<void> delete() async {
    try {
      await _storage.delete(key: _key, iOptions: _ios, aOptions: _android());
    } on PlatformException catch (e) {
      // Without usable biometrics Android refuses to open the store at all.
      // What it holds cannot be read either, so there is nothing left to do.
      if (!_isUnavailable('${e.message}')) rethrow;
    }
  }

  Future<T> _prompting<T>(Future<T> Function() operation) async {
    try {
      return await (defaultTargetPlatform == TargetPlatform.android
          ? _orDismissed(operation)
          : operation());
    } on PlatformException catch (e) {
      throw exceptionFor(e);
    }
  }

  /// How long after the prompt closed the answer may still arrive.
  static const Duration _answerGrace = Duration(seconds: 2);

  /// The storage plugin never answers when the prompt is closed with its
  /// Cancel button. The app gets the focus back at that moment, so no answer
  /// shortly after counts as a cancel.
  static Future<T> _orDismissed<T>(Future<T> Function() operation) async {
    final answer = Completer<T>();
    Timer? dismissed;
    var promptShown = false;
    final lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        dismissed?.cancel();
        if (state != AppLifecycleState.resumed) {
          promptShown = true;
        } else if (promptShown) {
          dismissed = Timer(_answerGrace, () {
            if (!answer.isCompleted) answer.completeError(const BiometricCancelledException());
          });
        }
      },
    );
    unawaited(
      operation().then(
        (value) {
          if (!answer.isCompleted) answer.complete(value);
        },
        onError: (Object e, StackTrace s) {
          if (!answer.isCompleted) answer.completeError(e, s);
        },
      ),
    );
    try {
      return await answer.future;
    } finally {
      dismissed?.cancel();
      lifecycle.dispose();
    }
  }

  /// The plugin's own check, or the Keystore refusing to make a key because
  /// there is a screen lock but no fingerprint or face.
  static bool _isUnavailable(String message) =>
      message.contains('BIOMETRIC_UNAVAILABLE') || message.contains('biometric must be enrolled');

  static final _androidError = RegExp(r'Biometric authentication error \[(-?\d+)\]');

  /// What a failed prompt means. Android reports `BiometricPrompt` error
  /// codes in the message, iOS a Security framework status in the details.
  @visibleForTesting
  static BiometricException exceptionFor(PlatformException e) {
    final message = e.message ?? '';
    final androidCode = int.tryParse(_androidError.firstMatch(message)?.group(1) ?? '');
    switch (androidCode) {
      case 3 || 5 || 10 || 13: // timeout, cancelled, user cancelled, negative button
        return const BiometricCancelledException();
      case 7 || 9: // lockout, permanent lockout
        return const BiometricLockedOutException('Too many failed biometric attempts.');
      case 11: // no biometrics enrolled
        return const BiometricEnrollmentChangedException('No biometrics are enrolled any more.');
    }
    if (message.toLowerCase().contains('permanently invalidated')) {
      return const BiometricEnrollmentChangedException('The enrolled biometrics changed.');
    }
    if (_isUnavailable(message)) {
      return BiometricUnavailableException(message);
    }
    return switch (e.details) {
      -128 => const BiometricCancelledException(), // errSecUserCanceled
      _ => BiometricException('Biometric storage failed: ${e.code} $message'),
    };
  }
}
