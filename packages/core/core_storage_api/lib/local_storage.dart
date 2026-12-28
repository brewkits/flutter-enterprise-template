import 'package:core_domain/storage/storage_key.dart';

/// Library-agnostic interface for local key-value persistence.
///
/// Implementation: `SecureStorage` (flutter_secure_storage: the Keychain on
/// iOS, Keystore-backed encryption on Android) lives in `flutter_base_core`.
/// Feature packages and global state cubits depend on this interface, not on the concrete implementation, so swapping
/// the storage engine only requires updating the DI registration.
abstract class LocalStorage {
  Future<LocalStorage> init();

  Future<void> write<T>(StorageKey key, T value);

  Future<T?> read<T>(StorageKey key);

  Future<void> delete(StorageKey key);

  Future<void> clearAll();

  // ── Convenience accessors ──────────────────────────────────────────────────

  Future<String?> getUser() => read<String>(StorageKey.userInfo);
  Future<void> setFCMToken(String token) => write(StorageKey.fcmToken, token);
  Future<String?> getFCMToken() => read<String>(StorageKey.fcmToken);
  Future<void> removeFCMToken() => delete(StorageKey.fcmToken);
  Future<void> setFCMTokenId(int id) =>
      write(StorageKey.fcmTokenId, id.toString());
  Future<String?> getFCMTokenId() => read<String>(StorageKey.fcmTokenId);
  Future<void> removeFCMTokenId() => delete(StorageKey.fcmTokenId);

  /// Clears only session-bound keys; preserves preferences and device keys.
  Future<void> clearSession() => Future.wait([
    delete(StorageKey.userAccessToken),
    delete(StorageKey.userRefreshToken),
    delete(StorageKey.sessionSigningKey),
    delete(StorageKey.userInfo),
    delete(StorageKey.userType),
    delete(StorageKey.appSetting),
    delete(StorageKey.outboxAccount),
    delete(StorageKey.subscription),
    delete(StorageKey.secureMemo),
    for (final key in appKeys)
      if (!key.keptAfterSignOut) delete(key),
  ]);

  /// The app's own keys (`AppExtensions.storageKeys`), so [clearSession]
  /// knows what to clear, also in the background isolate and for a value
  /// written by an earlier run.
  static List<StorageKey> appKeys = const [];

  /// Refuses an app key that is not in [appKeys]: its value would stay for
  /// the next person who signs in. Implementations call it before writing.
  static void checkDeclared(StorageKey key) {
    if (key.isApp && !appKeys.contains(key)) {
      throw StateError('$key is not listed in AppExtensions.storageKeys');
    }
  }
}
