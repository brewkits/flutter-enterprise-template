//@GeneratedMicroModule;CoreStoragePackageModule;package:core_storage/di/di.module.dart
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'dart:async' as _i687;

import 'package:core_storage/database/app_database.dart' as _i437;
import 'package:core_storage/database/daos/api_cache_dao.dart' as _i357;
import 'package:core_storage/database/daos/outbox_dao.dart' as _i431;
import 'package:core_storage/database/database_key_provider.dart' as _i1021;
import 'package:core_storage/local_storage/secure_storage.dart' as _i821;
import 'package:core_storage_api/local_storage.dart' as _i572;
import 'package:injectable/injectable.dart' as _i526;

class CoreStoragePackageModule extends _i526.MicroPackageModule {
// initializes the registration of main-scope dependencies inside of GetIt
  @override
  _i687.FutureOr<void> init(_i526.GetItHelper gh) async {
    await gh.singletonAsync<_i572.LocalStorage>(
      () => _i821.SecureStorage.create(),
      preResolve: true,
    );
    gh.lazySingleton<_i1021.DatabaseKeyProvider>(
        () => _i1021.DatabaseKeyProvider(gh<_i572.LocalStorage>()));
    gh.singleton<_i437.LocalDatabase>(
      () => _i437.LocalDatabase(gh<_i1021.DatabaseKeyProvider>()),
      dispose: (i) => i.close(),
    );
    gh.singleton<_i357.ApiCacheDao>(
        () => _i357.ApiCacheDao(gh<_i437.LocalDatabase>()));
    gh.singleton<_i431.OutboxDao>(
        () => _i431.OutboxDao(gh<_i437.LocalDatabase>()));
  }
}
