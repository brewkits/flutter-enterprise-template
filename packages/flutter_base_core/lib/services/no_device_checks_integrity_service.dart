import 'package:core_domain/services/i_app_integrity_service.dart';
import 'package:injectable/injectable.dart';

/// Runs no device checks and reports the device as safe: the base default
/// when no security integration is added (`flutter_base_security` replaces
/// it with freeRASP).
@LazySingleton(as: IAppIntegrityService)
class NoDeviceChecksIntegrityService implements IAppIntegrityService {
  @override
  Future<bool> isEnvironmentSafe() async => true;

  @override
  Future<String?> generateAttestationToken(String nonce) async => null;

  @override
  Future<bool> performFullIntegrityCheck() async => true;
}
