/// Device security for an app on flutter_base: freeRASP threat detection
/// (root or jailbreak, hooks, debugger, tampering), which also answers the
/// base's `IAppIntegrityService`. Add it with
/// `AppExtensions(integrations: [SecurityIntegration()])`.
///
/// freeRASP starts only in builds with `--dart-define=ENABLE_RASP=true` and
/// the `rasp*` values of the environment set.
library;

import 'package:core_domain/services/i_app_integrity_service.dart';
import 'package:flutter_base_core/constants/environment_validator.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_runtime/integration.dart';
import 'package:flutter_base_security/src/app_security_service.dart';
import 'package:flutter_base_security/src/freerasp_integrity_service.dart';
import 'package:get_it/get_it.dart';

export 'package:flutter_base_security/src/app_security_service.dart' show AppSecurityService;

/// freeRASP threat detection in place of the base's "no device checks".
class SecurityIntegration extends FlutterBaseIntegration {
  const SecurityIntegration();

  @override
  String get name => 'Security';

  @override
  void validateEnvironment(IEnvironment environment) => EnvironmentValidator.validateRasp(environment);

  @override
  Future<void> registerDependencies(GetIt di) async {
    if (!di.isRegistered<AppSecurityService>()) di.registerSingleton(AppSecurityService());
    di.registerLazySingleton<IAppIntegrityService>(() => FreeRaspIntegrityService(di<AppSecurityService>()));
  }

  @override
  Future<void> onStarted(GetIt di) => di<AppSecurityService>().initialize();
}
