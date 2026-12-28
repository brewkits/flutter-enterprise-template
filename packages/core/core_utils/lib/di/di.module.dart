//@GeneratedMicroModule;CoreUtilsPackageModule;package:core_utils/di/di.module.dart
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'dart:async' as _i687;

import 'package:core_utils/device_util.dart' as _i405;
import 'package:core_utils/random_util.dart' as _i622;
import 'package:injectable/injectable.dart' as _i526;

class CoreUtilsPackageModule extends _i526.MicroPackageModule {
// initializes the registration of main-scope dependencies inside of GetIt
  @override
  _i687.FutureOr<void> init(_i526.GetItHelper gh) {
    gh.factory<_i622.RandomUtil>(() => _i622.RandomUtil());
    gh.singletonAsync<_i405.DeviceUtil>(() {
      final i = _i405.DeviceUtil();
      return i.init().then((_) => i);
    });
  }
}
