import 'package:core_domain/storage/storage_key.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:flutter_test/flutter_test.dart';

/// In-memory implementation of [LocalStorage] for testing.
///
/// This verifies that the convenience methods on the abstract class
/// correctly delegate to the primitive [read], [write], and [delete]
/// methods that concrete implementations must provide.
class _FakeLocalStorage extends LocalStorage {
  final Map<String, dynamic> _store = {};

  @override
  Future<LocalStorage> init() async => this;

  @override
  Future<void> write<T>(StorageKey key, T value) async {
    _store[key.key] = value;
  }

  @override
  Future<T?> read<T>(StorageKey key) async {
    return _store[key.key] as T?;
  }

  @override
  Future<void> delete(StorageKey key) async {
    _store.remove(key.key);
  }

  @override
  Future<void> clearAll() async {
    _store.clear();
  }

  /// Expose store for assertions.
  Map<String, dynamic> get store => Map.unmodifiable(_store);
}

void main() {
  late _FakeLocalStorage storage;

  setUp(() async {
    storage = _FakeLocalStorage();
    await storage.init();
  });

  // ── Primitive operations ─────────────────────────────────────────────────

  group('Primitive operations', () {
    test('write and read a value', () async {
      await storage.write(StorageKey.themeApp, 'dark');
      final result = await storage.read<String>(StorageKey.themeApp);
      expect(result, 'dark');
    });

    test('read returns null for missing key', () async {
      final result = await storage.read<String>(StorageKey.themeApp);
      expect(result, isNull);
    });

    test('delete removes a value', () async {
      await storage.write(StorageKey.themeApp, 'dark');
      await storage.delete(StorageKey.themeApp);
      final result = await storage.read<String>(StorageKey.themeApp);
      expect(result, isNull);
    });

    test('clearAll removes all values', () async {
      await storage.write(StorageKey.themeApp, 'dark');
      await storage.write(StorageKey.languageApp, 'en');
      await storage.clearAll();
      expect(storage.store, isEmpty);
    });
  });

  // ── Convenience accessors ────────────────────────────────────────────────

  group('Convenience accessors', () {
    test('setFCMToken and getFCMToken', () async {
      await storage.setFCMToken('token_abc');
      final result = await storage.getFCMToken();
      expect(result, 'token_abc');
    });

    test('removeFCMToken clears the token', () async {
      await storage.setFCMToken('token_abc');
      await storage.removeFCMToken();
      final result = await storage.getFCMToken();
      expect(result, isNull);
    });

    test('setFCMTokenId and getFCMTokenId stores as string', () async {
      await storage.setFCMTokenId(42);
      final result = await storage.getFCMTokenId();
      expect(result, '42');
    });

    test('removeFCMTokenId clears the id', () async {
      await storage.setFCMTokenId(42);
      await storage.removeFCMTokenId();
      final result = await storage.getFCMTokenId();
      expect(result, isNull);
    });

    test('getUser reads userInfo key', () async {
      await storage.write(StorageKey.userInfo, '{"id":1}');
      final result = await storage.getUser();
      expect(result, '{"id":1}');
    });
  });

  // ── clearSession ─────────────────────────────────────────────────────────

  group('clearSession', () {
    test('clears only session keys, preserves preferences', () async {
      // Session keys — should be cleared.
      await storage.write(StorageKey.userAccessToken, 'at');
      await storage.write(StorageKey.userRefreshToken, 'rt');
      await storage.write(StorageKey.userInfo, '{"id":1}');
      await storage.write(StorageKey.userType, 'admin');
      await storage.write(StorageKey.appSetting, '{}');
      await storage.write(StorageKey.outboxAccount, 'user:1');
      await storage.write(StorageKey.secureMemo, 'a private note');

      // Preference keys — should survive.
      await storage.write(StorageKey.themeApp, 'dark');
      await storage.write(StorageKey.languageApp, 'ja');
      await storage.write(StorageKey.fcmToken, 'fcm_xyz');

      await storage.clearSession();

      // Session keys cleared.
      expect(await storage.read<String>(StorageKey.userAccessToken), isNull);
      expect(await storage.read<String>(StorageKey.userRefreshToken), isNull);
      expect(await storage.read<String>(StorageKey.userInfo), isNull);
      expect(await storage.read<String>(StorageKey.userType), isNull);
      expect(await storage.read<String>(StorageKey.appSetting), isNull);
      expect(await storage.read<String>(StorageKey.outboxAccount), isNull);
      expect(await storage.read<String>(StorageKey.secureMemo), isNull);

      // Preference keys still present.
      expect(await storage.read<String>(StorageKey.themeApp), 'dark');
      expect(await storage.read<String>(StorageKey.languageApp), 'ja');
      expect(await storage.read<String>(StorageKey.fcmToken), 'fcm_xyz');
    });

    test("clears the app's own keys, except those that belong to the phone", () async {
      const cart = StorageKey.app('cart');
      const seenIntro = StorageKey.app('seen_intro', keptAfterSignOut: true);
      LocalStorage.appKeys = const [cart, seenIntro];
      addTearDown(() => LocalStorage.appKeys = const []);
      await storage.write(cart, '3 teas');
      await storage.write(seenIntro, 'yes');

      await storage.clearSession();

      expect(await storage.read<String>(cart), isNull);
      expect(await storage.read<String>(seenIntro), 'yes');
    });

    test('an app key the app did not list is refused', () {
      expect(() => LocalStorage.checkDeclared(const StorageKey.app('cart')), throwsStateError);
      expect(() => LocalStorage.checkDeclared(StorageKey.themeApp), returnsNormally);
    });
  });
}
