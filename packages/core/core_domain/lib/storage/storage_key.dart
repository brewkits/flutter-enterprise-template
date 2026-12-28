import 'package:meta/meta.dart';

/// Where a value is kept in `LocalStorage`: the base's own slots, and an
/// app's through [StorageKey.app].
@immutable
class StorageKey {
  const StorageKey._(this.key, this.name) : isApp = false, keptAfterSignOut = false;

  /// A slot of an app's own. List every one in `AppExtensions.storageKeys`.
  ///
  /// It is cleared when the session ends, so the next person to sign in on
  /// this phone never reads it. [keptAfterSignOut] is for what belongs to
  /// the phone and not to a person, such as "has seen the introduction".
  ///
  /// ```dart
  /// const lastStore = StorageKey.app('last_store');
  /// ```
  const StorageKey.app(this.name, {this.keptAfterSignOut = false}) : key = 'app.$name', isApp = true;

  /// The name in the store. An app's start with `app.`, so none can take
  /// the place of a slot of the base, now or later.
  final String key;
  final String name;
  final bool isApp;

  /// Only says something about an app's own slot.
  final bool keptAfterSignOut;

  static const userAccessToken = StorageKey._('user_access_token', 'userAccessToken');
  static const userRefreshToken = StorageKey._('user_refresh_token', 'userRefreshToken');

  /// The backend-issued request-signing key of the current session
  /// (`SessionSigningKey.encode()`). Session-bound: cleared on logout.
  static const sessionSigningKey = StorageKey._('session_signing_key', 'sessionSigningKey');
  static const userType = StorageKey._('user_type', 'userType');
  static const userInfo = StorageKey._('user_info', 'userInfo');
  static const themeApp = StorageKey._('theme_app', 'themeApp');
  static const languageApp = StorageKey._('language', 'languageApp');
  static const fcmToken = StorageKey._('fcm_token', 'fcmToken');
  static const fcmTokenId = StorageKey._('fcm_token_id', 'fcmTokenId');
  static const appSetting = StorageKey._('app_setting', 'appSetting');
  static const uniqueDeviceKey = StorageKey._('unique_device_key', 'uniqueDeviceKey');

  /// No longer written. Installs from before [databaseMasterKey] kept the
  /// database key here, and DatabaseKeyProvider still moves it from here:
  /// without this slot their database could never be opened again.
  static const secureMemo = StorageKey._('secure_memo', 'secureMemo');

  /// SQLCipher master key for the local database ([DatabaseKeyProvider]).
  static const databaseMasterKey = StorageKey._('database_master_key', 'databaseMasterKey');
  static const pinnedFingerprints = StorageKey._('ssl_pinned_fingerprints', 'pinnedFingerprints');

  /// The biometric login token. Kept by `BiometricVault` behind the device's
  /// biometrics, never through `LocalStorage`.
  static const biometricToken = StorageKey._('biometric_token', 'biometricToken');

  /// Which account turned biometric login on, and the server's id for it
  /// (`BiometricEnrollment.encode()`). No secret: it can be read without a
  /// prompt. Kept across logouts, so the user can sign back in with it.
  static const biometricEnrollment = StorageKey._('biometric_enrollment', 'biometricEnrollment');

  /// Runtime API URL override used by the debug secret menu (non-production only).
  static const debugApiUrlOverride = StorageKey._('debug_api_url_override', 'debugApiUrlOverride');

  /// JSON map of per-flag local overrides set via the debug secret menu.
  /// Format: {"enable_partner_demo": true, "enable_biometric_login": false}
  static const debugFlagOverrides = StorageKey._('debug_flag_overrides', 'debugFlagOverrides');

  /// The user's analytics and crash-report choices
  /// (`TelemetryConsent.encode()`). Kept across logouts: it belongs to the
  /// device's user, not to the session.
  static const telemetryConsent = StorageKey._('telemetry_consent', 'telemetryConsent');

  /// What the backend last said the user has paid for
  /// (`flutter_base_purchases`), so it also counts offline. Session-bound.
  static const subscription = StorageKey._('subscription', 'subscription');

  /// Whose session queued writes in the outbox belong to: `user:<id>` after
  /// a login, or a random `session:<uuid>` for a session that did not say
  /// who it is. Cleared with the session, so writes queued by one account
  /// are never sent with another account's token.
  static const outboxAccount = StorageKey._('outbox_account', 'outboxAccount');

  /// The base's own slots.
  static const List<StorageKey> values = [
    userAccessToken,
    userRefreshToken,
    sessionSigningKey,
    userType,
    userInfo,
    themeApp,
    languageApp,
    fcmToken,
    fcmTokenId,
    appSetting,
    uniqueDeviceKey,
    secureMemo,
    databaseMasterKey,
    pinnedFingerprints,
    biometricToken,
    biometricEnrollment,
    debugApiUrlOverride,
    debugFlagOverrides,
    telemetryConsent,
    subscription,
    outboxAccount,
  ];

  @override
  bool operator ==(Object other) => other is StorageKey && key == other.key;

  @override
  int get hashCode => key.hashCode;

  @override
  String toString() => 'StorageKey($key)';
}
