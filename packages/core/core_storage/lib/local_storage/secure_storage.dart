import 'dart:io';

import 'package:core_domain/storage/storage_key.dart';
import 'package:core_storage/local_storage/install_marker.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:core_utils/log_util.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:injectable/injectable.dart';
import 'package:path_provider/path_provider.dart';

/// Concrete implementation of [LocalStorage] using `flutter_secure_storage`.
/// Provides encrypted, secure persistence for sensitive data.
///
/// The `@preResolve` + `@factoryMethod` combination tells Injectable's
/// code-generator to await `create()` before resolving this singleton.
/// This replaces the previous pattern of calling `init()` manually in
/// `setupDI()`, restoring proper injectable-driven DI.
@preResolve
@Singleton(as: LocalStorage)
class SecureStorage extends LocalStorage {
  late FlutterSecureStorage _storage;

  /// Readable from the first unlock after a reboot until the next reboot,
  /// including while the screen is locked, and never moved to another device.
  ///
  /// The background outbox sync reads the database key and the tokens from
  /// here, usually while the phone is locked. With the previous setting
  /// (`unlocked_this_device`) those reads failed whenever the screen was
  /// locked, so the background task could never run. Items stay bound to this
  /// device either way.
  static const KeychainAccessibility keychainAccessibility = KeychainAccessibility.first_unlock_this_device;

  static const KeychainAccessibility _previousAccessibility = KeychainAccessibility.unlocked_this_device;
  static const String _accessibilityMigratedKey = '__keychain_accessibility_v2';
  static const String _movingPrefix = '__moving_';

  /// Items written before [keychainAccessibility] changed keep their old
  /// accessibility until rewritten. Rewrites them once. Needs the device
  /// unlocked (it reads with the old setting); if that fails, for example in
  /// a background task, it tries again on the next start.
  @visibleForTesting
  static Future<void> migrateKeychainAccessibility(FlutterSecureStorage storage) async {
    try {
      if (await storage.containsKey(key: _accessibilityMigratedKey)) return;
      const old = IOSOptions(accessibility: _previousAccessibility);
      final items = await storage.readAll(iOptions: old);
      final left = await storage.readAll();
      for (final MapEntry(:key, :value) in left.entries.where((e) => e.key.startsWith(_movingPrefix))) {
        final original = key.substring(_movingPrefix.length);
        final present = left.containsKey(original) || items.containsKey(original);
        if (!present) await storage.write(key: original, value: value);
        await storage.delete(key: key);
      }
      for (final entry in items.entries) {
        // The old item must go before the new one can be written. Killed in
        // between, the app would lose it, and with it the database key: the
        // copy is what the next start restores.
        if (!entry.key.startsWith(_movingPrefix)) {
          await storage.write(key: '$_movingPrefix${entry.key}', value: entry.value);
          await storage.delete(key: entry.key, iOptions: old);
          await storage.write(key: entry.key, value: entry.value);
          await storage.delete(key: '$_movingPrefix${entry.key}');
        }
      }
      await storage.write(key: _accessibilityMigratedKey, value: '1');
      if (items.isNotEmpty) {
        Log.i('SecureStorage: moved ${items.length} keychain item(s) to $keychainAccessibility');
      }
    } on Exception catch (e, stack) {
      Log.w('SecureStorage: keychain accessibility migration deferred', error: e, stackTrace: stack);
    }
  }

  /// Called by Injectable's generated code.
  @factoryMethod
  static Future<SecureStorage> create() async {
    final instance = SecureStorage();
    await instance.init();
    if (Platform.isIOS || Platform.isMacOS) {
      await migrateKeychainAccessibility(instance._storage);
    }
    return instance;
  }

  @override
  Future<LocalStorage> init() async {
    const iOSOptions = IOSOptions(accessibility: keychainAccessibility);
    _storage = const FlutterSecureStorage(
      iOptions: iOSOptions,
    );
    if (Platform.isIOS || Platform.isMacOS) {
      await _wipeKeychainLeftFromEarlierInstall();
    }
    return this;
  }

  /// Keychain items outlive an uninstall on iOS and macOS, so a reinstalled
  /// app would pick up the previous install's tokens and database key. Runs
  /// before anything reads secure storage (this class is pre-resolved in DI).
  /// See [InstallMarker] for how an update is told apart from a reinstall.
  Future<void> _wipeKeychainLeftFromEarlierInstall() async {
    try {
      final marker = InstallMarker(await getApplicationSupportDirectory());
      if (await marker.isFreshInstall()) {
        Log.i('SecureStorage: fresh install, clearing keychain items left '
            'from an earlier install');
        await _storage.deleteAll();
        await marker.markInstalled();
      }
    } on Exception catch (e, stack) {
      // Never block startup over this; the worst case is the old behaviour.
      Log.e('SecureStorage: install check failed', error: e, stackTrace: stack);
    }
  }

  @override
  Future<void> write<T>(StorageKey storageKey, T value) async {
    LocalStorage.checkDeclared(storageKey);
    // If value is null, treat as delete
    if (value == null) {
      return delete(storageKey);
    }

    // Convert value to string for storage
    String stringValue;
    if (value is String) {
      stringValue = value;
    } else if (value is int || value is double || value is bool) {
      stringValue = value.toString();
    } else {
      // For complex objects, assume caller handled JSON or use default toString
      // In this framework, complex objects (User, etc.) are usually encoded to JSON before write
      stringValue = value.toString();
    }

    await _storage.write(key: storageKey.key, value: stringValue);
  }

  @override
  Future<T?> read<T>(StorageKey storageKey) async {
    final value = await _storage.read(key: storageKey.key);
    if (value == null) return null;

    // Type casting based on expected return type
    if (T == String) {
      return value as T;
    } else if (T == int) {
      return int.tryParse(value) as T?;
    } else if (T == double) {
      return double.tryParse(value) as T?;
    } else if (T == bool) {
      return (value.toLowerCase() == 'true') as T?;
    }

    // For complex types, the caller will handle JSON decoding from the String result
    return value as T?;
  }

  @override
  Future<void> delete(StorageKey storageKey) async {
    await _storage.delete(key: storageKey.key);
  }

  @override
  Future<void> clearAll() async {
    await _storage.deleteAll();
  }
}
