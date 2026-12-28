import 'package:core_domain/services/i_app_integrity_service.dart';
import 'package:flutter_base_security/src/app_security_service.dart';

/// [IAppIntegrityService] from freeRASP: the device is safe while freeRASP
/// has reported no threat. freeRASP does not issue attestation tokens, so
/// [generateAttestationToken] returns null.
class FreeRaspIntegrityService implements IAppIntegrityService {
  FreeRaspIntegrityService(this._security);

  final AppSecurityService _security;

  @override
  Future<bool> isEnvironmentSafe() async => _security.detectedThreats.isEmpty;

  @override
  Future<String?> generateAttestationToken(String nonce) async => null;

  @override
  Future<bool> performFullIntegrityCheck() => isEnvironmentSafe();
}
