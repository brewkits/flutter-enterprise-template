import 'package:core_network/di/di.module.dart';
import 'package:core_storage/di/di.module.dart';
import 'package:core_utils/di/di.module.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

/// The global GetIt service locator instance.
final GetIt di = GetIt.instance;

/// Initialize the dependency injection graph at the core level.
/// This generates a MicroPackageModule that will be consumed by the host app.
///
/// The packages split from this one are registered by it, so an app that
/// lists `FlutterBaseCorePackageModule` gets all of them.
@InjectableInit.microPackage(
  externalPackageModulesBefore: [
    ExternalModule(CoreUtilsPackageModule),
    ExternalModule(CoreStoragePackageModule),
    ExternalModule(CoreNetworkPackageModule),
  ],
)
void initMicroPackage() {}
