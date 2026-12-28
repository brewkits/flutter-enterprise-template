/// All product feature flags controlled via Firebase Remote Config.
///
/// Add a new entry here when a feature needs a remote kill-switch or
/// a phased rollout. The string value is the Remote Config parameter key.
enum FeatureFlag {
  enablePartnerDemo('enable_partner_demo'),
  enableNewOnboarding('enable_new_onboarding'),
  enableBiometricLogin('enable_biometric_login');

  const FeatureFlag(this.remoteKey);

  /// The parameter key as stored in Firebase Remote Config.
  final String remoteKey;
}
