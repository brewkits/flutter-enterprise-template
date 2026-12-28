/// Centralized, compile-time-safe taxonomy for all analytics events.
///
/// Log via [AnalyticsService.logTaxonomyEvent] rather than passing raw
/// strings to [AnalyticsService.logFeatureEvent] — a typo in a string literal
/// produces silent data loss in dashboards that a typo'd enum value cannot.
enum AnalyticsEvent {
  // ── Authentication ────────────────────────────────────────────────────────
  loginSuccess('login_success'),
  loginFailed('login_failed'),
  logout('logout'),
  biometricPromptShown('biometric_prompt_shown'),
  biometricAuthSuccess('biometric_auth_success'),
  biometricAuthFailed('biometric_auth_failed'),

  // ── Session ───────────────────────────────────────────────────────────────
  sessionExpired('session_expired'),
  sessionRenewed('session_renewed'),

  // ── Feature: Home ─────────────────────────────────────────────────────────
  homePullToRefresh('home_pull_to_refresh'),
  homeBannerTapped('home_banner_tapped'),
  demoItemTapped('demo_item_tapped'),

  // ── Network / Error ───────────────────────────────────────────────────────
  offlineQueueSynced('offline_queue_synced'),
  apiError('api_error'),
  exceptionCaught('exception_caught');

  const AnalyticsEvent(this.eventName);

  /// The literal string sent to the analytics provider.
  final String eventName;
}

/// Centralized taxonomy for user properties (e.g. traits).
class UserProperties {
  UserProperties._();

  static const String userRole = 'user_role';
  static const String appTheme = 'app_theme';
  static const String hasBiometricEnabled = 'has_biometric_enabled';
}
