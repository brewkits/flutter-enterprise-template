import 'dart:convert';

import 'package:core_domain/storage/storage_key.dart';
import 'package:core_network/ssl_config.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:core_utils/asymmetric_verifier.dart';
import 'package:core_utils/log_util.dart';
import 'package:injectable/injectable.dart';

/// Manages the active set of SSL certificate fingerprints used for pinning.
///
/// Starts with the compile-time [SslConfig.allowedFingerprints] baseline and
/// can be extended at runtime with OTA-fetched fingerprints that have been
/// verified by the app layer (signature checked, source trusted).
///
/// ## OTA update flow
/// 1. App fetches a signed JSON payload from a CDN or Firebase Remote Config
///    using a NON-pinned Dio instance (`RestClient.getDio(customUrl: ...)`).
/// 2. App verifies the RSA-PSS signature with the bundled public key.
/// 3. App calls [updateFingerprints] with the verified list.
/// 4. [RestClient] reads [effectiveFingerprints] on every TLS handshake —
///    the new fingerprints take effect immediately without restarting.
///
/// ## Persistence
/// [loadFromStorage] / [updateFingerprints] persist OTA fingerprints to
/// [LocalStorage] so they survive app restarts without a new remote fetch.
/// The hardcoded list from [SslConfig.allowedFingerprints] is always included
/// so a bad remote update can never lock the user out completely.
@lazySingleton
class PinningStore {
  /// Effective fingerprints: hardcoded baseline + any verified OTA additions.
  ///
  /// Immutable snapshot replaced atomically on update.
  List<String> _fingerprints = List.unmodifiable(SslConfig.allowedFingerprints);

  /// Compile-time pins: [SslConfig.allowedFingerprints] plus the app's own
  /// ([addBaseline]). An OTA update can add to these but never remove them.
  List<String> _baseline = List.unmodifiable(SslConfig.allowedFingerprints);
  List<String> _ota = const [];

  /// Adds the app's own pinned fingerprints (`AppExtensions.pinnedCertificates`)
  /// to the baseline, so an app built on the base pins its API without
  /// editing [SslConfig]. Call before the first request.
  void addBaseline(List<String> fingerprints) {
    if (fingerprints.isEmpty) return;
    // Hex certificate pins are case-insensitive; base64 public-key pins are
    // not, so only the former are normalised.
    _baseline = List.unmodifiable({
      ..._baseline,
      ...fingerprints.map((f) => f.trim()).map((f) => f.startsWith('sha256/') ? f : f.toUpperCase()),
    });
    _merge(_ota);
  }

  /// The current effective set of pinned fingerprints.
  ///
  /// [RestClient._setupSecurity] reads this on every TLS handshake, so a call
  /// to [updateFingerprints] applies to all subsequent connections immediately.
  List<String> get effectiveFingerprints => _fingerprints;

  /// Version of the OTA list currently applied (0 = none). A signed payload
  /// is accepted only with a higher version, so an old signed list — perhaps
  /// one that still trusts a retired certificate — cannot be replayed.
  int _appliedVersion = 0;

  /// Loads any previously persisted OTA fingerprints from [storage].
  ///
  /// Must be called once during app init (after [LocalStorage] is ready) before
  /// [RestClient] makes its first pinned request. Safe to call multiple times.
  ///
  /// A saved list past its `expires_at` is not applied (the baseline pins
  /// still are); its version is kept, so an older list cannot be replayed.
  /// A list saved before expiry dates were kept has none and still loads.
  Future<void> loadFromStorage(LocalStorage storage, {DateTime? now}) async {
    try {
      final cached = await storage.read<String>(StorageKey.pinnedFingerprints);
      if (cached == null) return;
      final decoded = jsonDecode(cached);
      final List<dynamic> list;
      if (decoded is Map && decoded['fingerprints'] is List) {
        list = decoded['fingerprints'] as List;
        _appliedVersion = (decoded['version'] as num?)?.toInt() ?? 0;
        final rawExpiry = decoded['expires_at'];
        final expiresAt = rawExpiry is String ? DateTime.tryParse(rawExpiry) : null;
        if (expiresAt != null && !expiresAt.isAfter(now ?? DateTime.now())) {
          Log.w('PinningStore: saved pin list v$_appliedVersion expired at $expiresAt — ignored.');
          return;
        }
      } else if (decoded is List) {
        list = decoded; // written by an older build, unversioned
      } else {
        return;
      }
      final ota = list.whereType<String>().toList();
      if (ota.isNotEmpty) {
        _merge(ota);
        Log.d(
          'PinningStore: loaded ${ota.length} OTA fingerprint(s) from storage',
        );
      }
    } on Exception catch (e) {
      Log.w('PinningStore: could not load cached fingerprints', error: e);
    }
  }

  /// Replaces the OTA portion of the effective fingerprint list.
  ///
  /// Only call this after verifying the remote payload's signature.
  /// The hardcoded [SslConfig.allowedFingerprints] are always kept alongside
  /// the new list — a remote update can ADD but never REMOVE the baseline.
  ///
  /// Persists the verified list (with its [version]) so it survives restarts.
  Future<void> updateFingerprints(
    List<String> verified,
    LocalStorage storage, {
    int version = 0,
    String? expiresAt,
  }) async {
    _merge(verified);
    _appliedVersion = version;
    try {
      await storage.write(
        StorageKey.pinnedFingerprints,
        jsonEncode({
          'version': version,
          'fingerprints': verified,
          'expires_at': ?expiresAt,
        }),
      );
      Log.d('PinningStore: updated to ${_fingerprints.length} fingerprint(s)');
    } on Exception catch (e) {
      Log.w('PinningStore: could not persist updated fingerprints', error: e);
    }
  }

  void _merge(List<String> ota) {
    _ota = List.unmodifiable(ota);
    final merged = {..._baseline, ...ota}.toList();
    _fingerprints = List.unmodifiable(merged);
  }

  /// The exact string the signer signs, and the only one verified:
  /// `{"expires_at":"<ISO-8601 UTC>","fingerprints":[...],"version":<int>}`
  /// with keys in that order and no whitespace.
  static String canonicalPinPayload({
    required List<String> fingerprints,
    required int version,
    required String expiresAt,
  }) => jsonEncode({
    'expires_at': expiresAt,
    'fingerprints': fingerprints,
    'version': version,
  });

  /// Verifies and applies a signed pin payload:
  /// ```json
  /// {
  ///   "fingerprints": ["AB12...", "CD34..."],
  ///   "version": 7,
  ///   "expires_at": "2027-06-30T00:00:00Z",
  ///   "signature": "<base64 RSA-PSS SHA-256 of canonicalPinPayload>"
  /// }
  /// ```
  /// Rejected when the signature does not verify, the payload has expired,
  /// its version is not newer than the one applied, or the list is empty.
  Future<bool> updateFingerprintsWithSignature(
    String payloadJson,
    LocalStorage storage,
    AsymmetricSignatureVerifier verifier, {
    DateTime? now,
  }) async {
    try {
      final data = jsonDecode(payloadJson) as Map<String, dynamic>;
      final fingerprints = List<String>.from(data['fingerprints'] as List);
      final version = (data['version'] as num).toInt();
      final expiresAt = data['expires_at'] as String;
      final signature = data['signature'] as String;

      final content = canonicalPinPayload(
        fingerprints: fingerprints,
        version: version,
        expiresAt: expiresAt,
      );
      if (!verifier.verify(content, signature)) {
        Log.w('PinningStore: SSL Pinning signature verification FAILED.');
        return false;
      }
      if (!DateTime.parse(expiresAt).isAfter(now ?? DateTime.now())) {
        Log.w('PinningStore: signed pin list expired at $expiresAt — ignored.');
        return false;
      }
      if (version <= _appliedVersion) {
        Log.w(
          'PinningStore: pin list v$version is not newer than '
          'v$_appliedVersion — ignored (possible replay).',
        );
        return false;
      }
      if (fingerprints.isEmpty) return false;

      await updateFingerprints(
        fingerprints,
        storage,
        version: version,
        expiresAt: expiresAt,
      );
      Log.d('PinningStore: applied signed pin list v$version.');
      return true;
    } on Object catch (e) {
      Log.e('PinningStore: Failed to verify signed fingerprints payload', error: e);
      return false;
    }
  }
}
