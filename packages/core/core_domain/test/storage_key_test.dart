import 'package:core_domain/storage/storage_key.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // ── StorageKey ────────────────────────────────────────────────────────────

  group('StorageKey', () {
    test('each key has a unique string value', () {
      final keys = StorageKey.values.map((k) => k.key).toList();
      final uniqueKeys = keys.toSet();
      expect(
        uniqueKeys.length,
        keys.length,
        reason: 'All StorageKey.key strings must be unique to prevent '
            'accidental overwrites in the key-value store.',
      );
    });

    test('key strings are non-empty', () {
      for (final key in StorageKey.values) {
        expect(key.key, isNotEmpty, reason: '${key.name} must have a non-empty key');
      }
    });

    test('known keys have expected string values', () {
      expect(StorageKey.userAccessToken.key, 'user_access_token');
      expect(StorageKey.userRefreshToken.key, 'user_refresh_token');
      expect(StorageKey.fcmToken.key, 'fcm_token');
      expect(StorageKey.themeApp.key, 'theme_app');
      expect(StorageKey.languageApp.key, 'language');
      expect(StorageKey.pinnedFingerprints.key, 'ssl_pinned_fingerprints');
      expect(StorageKey.debugApiUrlOverride.key, 'debug_api_url_override');
      expect(StorageKey.biometricToken.key, 'biometric_token');
    });

    test('values contains all expected keys', () {
      final names = StorageKey.values.map((k) => k.name).toSet();
      expect(names, contains('userAccessToken'));
      expect(names, contains('userRefreshToken'));
      expect(names, contains('pinnedFingerprints'));
      expect(names, contains('debugFlagOverrides'));
    });

    test("an app's key never takes a base slot", () {
      for (final key in StorageKey.values) {
        expect(StorageKey.app(key.key).key, isNot(key.key));
        expect(StorageKey.app(key.key), isNot(key));
        expect(key.key, isNot(startsWith('app.')));
      }
      expect(const StorageKey.app('cart'), const StorageKey.app('cart', keptAfterSignOut: true));
    });
  });
}
