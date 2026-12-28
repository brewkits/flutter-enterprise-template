import 'package:feature_{{feature_name.snakeCase()}}/di/{{feature_name.snakeCase()}}_di.module.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

/// Generates `Feature{{feature_name.pascalCase()}}PackageModule` in the
/// `.module.dart` file next to this one (`melos run gen`).
@InjectableInit.microPackage()
void initMicroPackage() {}

/// Registers this feature's classes. An app calls it from
/// `AppExtensions.registerDependencies`.
Future<void> register{{feature_name.pascalCase()}}Feature(GetIt di) async =>
    Feature{{feature_name.pascalCase()}}PackageModule().init(GetItHelper(di));
