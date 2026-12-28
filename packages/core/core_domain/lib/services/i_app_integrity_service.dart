/// Interface for application integrity and server-side attestation.
///
/// Combines local jailbreak/root detection with robust, backend-verified
/// attestation (Google Play Integrity / Apple App Attest).
abstract class IAppIntegrityService {
  /// Checks if the local environment is safe (no jailbreak, no developer mode, etc).
  ///
  /// This is a fast, offline check suitable for blocking app startup.
  Future<bool> isEnvironmentSafe();

  /// Generates a hardware-backed attestation token for the given [nonce].
  ///
  /// This token should be sent to the backend for verification.
  /// Returns null if attestation is not supported or failed.
  Future<String?> generateAttestationToken(String nonce);

  /// Performs a full integrity check (Local + Remote Attestation).
  Future<bool> performFullIntegrityCheck();
}
