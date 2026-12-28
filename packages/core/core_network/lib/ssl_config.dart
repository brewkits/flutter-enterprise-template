import 'package:core_network/certificate_pin.dart' show CertificatePin;
import 'package:core_network/rest_client.dart' show RestClient;

/// Certificate pins for the production API.
///
/// Each entry is either a **public-key pin**, `sha256/<base64>` (the SHA-256
/// of the certificate's SubjectPublicKeyInfo, recommended), or an older
/// **certificate pin**, 64 hex characters (the SHA-256 of the whole
/// certificate). See [CertificatePin]. Pins are checked after the platform's
/// normal certificate checks, never instead of them (`PinnedHttpClientAdapter`).
///
/// ## How to obtain pins
/// ```bash
/// tools/get_ssl_fingerprints.sh api.yourapp.com      # the live key
/// tools/get_ssl_fingerprints.sh --key backup_key.pem # a backup key
/// ```
///
/// ## Rotation strategy
/// Pin two keys: the one the server uses and a backup key kept offline.
///   1. Renew certificates with the same key (`certbot --reuse-key`, or a
///      CSR from the same key): the pin does not change.
///   2. To change keys, switch the server to the backup key (already
///      pinned), then ship a release that pins a new backup.
/// With certificate pins instead, every renewal needs a release first.
///
/// ## ⚠️ Before releasing to production
/// Add the real pins here or in `AppExtensions.pinnedCertificates`. The
/// [RestClient] blocks ALL connections in production while none is set.
class SslConfig {
  SslConfig._();

  /// The pinned keys or certificates, in either format above.
  ///
  /// Add your real production pins here:
  static const List<String> allowedFingerprints = [
    // TODO(team): Replace with actual production certificate fingerprints.
    // See comment above for how to obtain them.
    // Example format: 'sha256/AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8=',
  ];

  /// Returns true if [allowedFingerprints] contains at least one real fingerprint.
  ///
  /// Used by [RestClient] to detect misconfigured production builds.
  static bool get isConfigured => allowedFingerprints.isNotEmpty;

  /// ## Emergency rotation strategy (hardcoded-fingerprint risk)
  ///
  /// Hardcoding fingerprints in the app binary means an unplanned certificate
  /// rotation (CA compromise, cert expiry with no pre-pinning) will block ALL
  /// users until a new build reaches the store — typically 24–72 h.
  ///
  /// ### Recommended mitigation (pick one tier):
  ///
  /// **Tier 1 — Always have two fingerprints pinned (zero-cost, lowest risk):**
  ///   - Pin the current cert AND the next cert (already documented above).
  ///   - Before any cert expires, ship a new release with the next-next cert.
  ///
  /// **Tier 2 — Firebase Remote Config fallback (medium complexity):**
  ///   - Store a signed JSON array of fingerprints in Remote Config:
  ///       `{ "fingerprints": ["ABCD...", "EF12..."], "sig": "<HMAC-SHA256>" }`
  ///   - On app start (before first request), fetch and verify the signature
  ///     with a public key bundled in the binary.
  ///   - Cache the verified list in `LocalStorage`; fall back to the hardcoded
  ///     list when the cache is absent or the fetch fails.
  ///   - Remote Config must be fetched via a non-pinned Dio instance
  ///     (`getDio(customUrl: ...)`) to avoid the chicken-and-egg problem.
  ///
  /// **Tier 3 — OTA config endpoint (highest flexibility, highest complexity):**
  ///   - Dedicate a lightweight, long-lived config URL on a separate CDN that
  ///     is exempt from pinning.
  ///   - Same signed-JSON approach as Tier 2.
  ///
  /// The HMAC signature on the remote payload is critical — without it, an
  /// attacker who can MITM the config fetch could push their own certificate
  /// fingerprint and defeat pinning entirely.
}
