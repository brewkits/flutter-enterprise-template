/// Static server configuration.
class ServerConfig {
  const ServerConfig({
    this.apiKey = 'mock-api-key',
    this.jwtSecret = 'mock-jwt-secret',
    this.accessTokenTtl = const Duration(minutes: 5),
    this.hmacTolerance = const Duration(minutes: 5),
    this.requireHmac = true,
    this.requireApiKey = true,
    this.chaosSeed = 42,
    this.issueSigningKeys = true,
    this.requireSessionSignature = false,
    this.appKeySignatureRetired = false,
    this.signingKeyTtl = const Duration(hours: 1),
    this.refreshReuseGrace = Duration.zero,
    this.biometricTokenTtl = const Duration(days: 90),
  });

  /// Shared `X-Api-Key`. The client also derives its HMAC key from this value
  /// (`xApiKey + deviceId`), which is exactly why request signing here is
  /// tamper/replay resistance and NOT client authentication.
  final String apiKey;

  final String jwtSecret;
  final Duration accessTokenTtl;

  /// Allowed difference between the signed timestamp and the server clock.
  final Duration hmacTolerance;

  final bool requireHmac;
  final bool requireApiKey;

  /// Seed for probabilistic chaos so runs are reproducible.
  final int chaosSeed;

  /// Login and refresh return a per-session signing key
  /// (`signing_key_id`, `signing_key`, `signing_key_expires_at`).
  final bool issueSigningKeys;

  /// Authenticated routes accept only the session-key signature (v2) and
  /// reject the app-key signature (v1). Off by default so older clients and
  /// tests keep working; turn it on to test a backend that enforces v2.
  final bool requireSessionSignature;

  /// The app-key signature (v1) is no longer accepted anywhere: routes that
  /// need a session take only the session-key signature (v2), and the
  /// public ones (login, refresh) take requests with no signature. Models a
  /// backend that switched v1 off once every client got session keys; the
  /// client side is `AppExtensions(appKeySigning: false)`.
  final bool appKeySignatureRetired;

  /// How long a signing key is accepted. A refresh issues a new key; the
  /// previous one keeps working until it expires, for requests in flight.
  final Duration signingKeyTtl;

  /// For how long a used refresh token is accepted once more, as long as the
  /// one it was exchanged for has never been used. Without it, an app that
  /// loses the answer of a refresh (killed, or offline at that moment) is
  /// signed out: its only token looks stolen.
  final Duration refreshReuseGrace;

  /// How long a device can sign in with biometrics before the password is
  /// asked for again.
  final Duration biometricTokenTtl;
}
