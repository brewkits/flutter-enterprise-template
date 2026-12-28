import 'dart:convert';

import 'package:core_network/pinning_store.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:core_utils/asymmetric_verifier.dart';
import 'package:core_utils/log_util.dart';
import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';
import 'package:meta/meta.dart';

/// Periodically fetches verified SSL fingerprints from an OTA source.
///
/// This service implements "Tier 3" security from `ssl_config.dart`.
/// It ensures that the app can rotate its SSL pins without a Store release,
/// while protecting against CDN compromises via asymmetric signatures.
@lazySingleton
class PinUpdaterService {
  PinUpdaterService(this._pinningStore, this._localStorage)
    : _otaEnabled = !_kPublicKeyPem.contains('(example)') {
    if (!_otaEnabled) {
      Log.w(
        'PinUpdater: OTA pin updates are DISABLED because _kPublicKeyPem is '
        'still the placeholder. Replace it with your public key to enable them.',
      );
    }
  }

  /// Behaves as if a real public key were configured.
  @visibleForTesting
  PinUpdaterService.test(this._pinningStore, this._localStorage)
    : _otaEnabled = true;

  /// False while the placeholder key is in place: no remote pin list is then
  /// fetched or applied. Production pinning is enforced separately by
  /// RestClient and does not depend on this.
  final bool _otaEnabled;

  final PinningStore _pinningStore;
  final LocalStorage _localStorage;

  /// RSA Public Key for verifying the OTA pin list.
  /// ⚠️ In production, replace with your actual PEM public key.
  static const _kPublicKeyPem = '''
-----BEGIN PUBLIC KEY-----
MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEA7V9... (example)
-----END PUBLIC KEY-----
''';

  /// Exposes the public key for verification.
  static const String publicKeyPem = _kPublicKeyPem;

  /// Verifies a signed JSON payload and applies the updated fingerprints.
  Future<bool> verifyAndApplyOtaPayload(String payloadJson) async {
    if (!_otaEnabled) return false;
    try {
      final verifier = AsymmetricSignatureVerifier(_kPublicKeyPem);
      return _pinningStore.updateFingerprintsWithSignature(
        payloadJson,
        _localStorage,
        verifier,
      );
    } on Exception catch (e) {
      Log.e('PinUpdaterService: failed to verify and apply OTA payload', error: e);
      return false;
    }
  }

  /// Fetches a signed pin payload from [pinsUrl] and applies it through the
  /// same checks as [verifyAndApplyOtaPayload] (signature, expiry, version).
  ///
  /// [dio] MUST be a non-pinned instance to avoid a circular dependency.
  Future<void> refreshPins(Dio dio, String pinsUrl) async {
    if (!_otaEnabled) return;
    try {
      Log.d('PinUpdater: fetching OTA pins from $pinsUrl');
      final response = await dio.get<dynamic>(pinsUrl);
      final data = response.data;
      final String payload;
      if (data is Map<String, dynamic>) {
        payload = jsonEncode(data);
      } else if (data is String) {
        payload = data;
      } else {
        Log.w('PinUpdater: invalid response format');
        return;
      }
      final applied = await verifyAndApplyOtaPayload(payload);
      if (!applied) {
        Log.e('❌ PinUpdater: OTA pin payload rejected (see PinningStore log).');
      }
    } on Exception catch (e) {
      Log.e('PinUpdater: error during pin refresh', error: e);
    }
  }
}
