import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:core_domain/storage/storage_key.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:injectable/injectable.dart';
import 'package:meta/meta.dart';

/// Provides a secure master key for database encryption.
///
/// The key is generated once on the first app launch and stored securely
/// in the OS keychain/keystore via [LocalStorage], under its own
/// [StorageKey.databaseMasterKey] slot.
///
/// Older builds kept the key in [StorageKey.secureMemo], a slot that also held
/// text the user wrote. [getMasterKey] moves such a key to its own slot once.
@lazySingleton
class DatabaseKeyProvider {
  DatabaseKeyProvider(this._localStorage);

  final LocalStorage _localStorage;
  String? _cachedKey;
  Future<String>? _pendingKey;

  /// Number of random bytes in a key (256 bits).
  static const int keyLengthBytes = 32;

  /// Returns the existing master key or generates a new 256-bit key.
  ///
  /// Calls made at the same time share one result. On the first launch the
  /// base database and a feature database used to generate a key each; only
  /// one was kept, and the other database could not be read again.
  Future<String> getMasterKey() async {
    if (_cachedKey != null) return _cachedKey!;
    final pending = _pendingKey;
    if (pending != null) return pending;
    final load = _loadOrCreateKey();
    _pendingKey = load;
    try {
      return await load;
    } finally {
      if (identical(_pendingKey, load)) _pendingKey = null;
    }
  }

  Future<String> _loadOrCreateKey() async {

    // 1. The key's own slot.
    final storedKey = await _localStorage.read<String>(
      StorageKey.databaseMasterKey,
    );
    if (storedKey != null && storedKey.isNotEmpty) {
      _cachedKey = storedKey;
      return storedKey;
    }

    // 2. A key written by an older build into the memo slot.
    final legacy = await _localStorage.read<String>(StorageKey.secureMemo);
    if (legacy != null && looksLikeGeneratedKey(legacy)) {
      await _localStorage.write(StorageKey.databaseMasterKey, legacy);
      await _localStorage.delete(StorageKey.secureMemo);
      _cachedKey = legacy;
      return legacy;
    }
    // Anything else in the memo slot is the user's memo: leave it alone.

    // 3. Generate a new 256-bit secure random key.
    final random = Random.secure();
    final keyBytes = Uint8List.fromList(
      List.generate(keyLengthBytes, (_) => random.nextInt(256)),
    );
    final newKey = base64Url.encode(keyBytes);

    await _localStorage.write(StorageKey.databaseMasterKey, newKey);
    _cachedKey = newKey;

    return newKey;
  }

  /// Deletes the master key from secure storage and clears the cache.
  Future<void> resetMasterKey() async {
    // A load still running would put the old key back.
    try {
      await _pendingKey;
    } on Object catch (_) {}
    _cachedKey = null;
    await _localStorage.delete(StorageKey.databaseMasterKey);
  }

  /// Whether [value] has the exact shape [getMasterKey] generates:
  /// base64url of [keyLengthBytes] bytes. A memo typed by a person is
  /// practically never that.
  @visibleForTesting
  static bool looksLikeGeneratedKey(String value) {
    if (value.length != 44 || !value.endsWith('=')) return false;
    try {
      return base64Url.decode(value).length == keyLengthBytes;
    } on FormatException {
      return false;
    }
  }
}
