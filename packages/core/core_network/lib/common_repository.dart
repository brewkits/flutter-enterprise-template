import 'dart:async' show unawaited;
import 'dart:convert';

import 'package:core_domain/config/core_global.dart';
import 'package:core_domain/constants/enum/app_theme.dart';
import 'package:core_domain/constants/enum/language.dart';
import 'package:core_domain/domain/app_setting.dart';
import 'package:core_domain/storage/storage_key.dart';
import 'package:core_global_states/common_repository.dart';
import 'package:core_network/app_setting_remote_data_source.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:core_utils/log_util.dart';
import 'package:injectable/injectable.dart';

export 'package:core_global_states/common_repository.dart';

/// Implementation of [CommonRepository].
@Singleton(as: CommonRepository)
class CommonRepositoryImpl extends CommonRepository {
  CommonRepositoryImpl(this._storage, this._appSettingRemoteDataSource);

  final LocalStorage _storage;
  final AppSettingRemoteDataSource _appSettingRemoteDataSource;

  @override
  Future<AppTheme> getTheme() async {
    final themeName = await _storage.read<String>(StorageKey.themeApp);
    return toAppTheme(themeName);
  }

  @override
  Future<void> setTheme(AppTheme theme) async {
    return _storage.write(StorageKey.themeApp, theme.name);
  }

  @override
  Future<Language?> getLanguage() async {
    final languageCode = await _storage.read<String>(StorageKey.languageApp);
    return languageCode != null ? Language.fromCode(languageCode) : null;
  }

  @override
  Future<void> setLanguage(Language language) async {
    return _storage.write(StorageKey.languageApp, language.code);
  }

  @override
  Future<void> getAppSetting() async {
    final localAppSettingJson = await _storage.read<String>(
      StorageKey.appSetting,
    );
    AppSetting? cachedSetting;
    if (localAppSettingJson != null) {
      try {
        cachedSetting = AppSetting.fromJson(
          jsonDecode(localAppSettingJson) as Map<String, dynamic>,
        );
      } on Object catch (e) {
        Log.e(
          '[CommonRepository] Failed to parse cached app setting',
          error: e,
        );
      }
    }

    appSetting = cachedSetting ?? environment.toAppSetting();

    unawaited(_syncAppSettingFromRemote());
  }

  Future<void> _syncAppSettingFromRemote() async {
    try {
      final response = await _appSettingRemoteDataSource.getAppSettings();
      await _storage.write(
        StorageKey.appSetting,
        jsonEncode(response.toJson()),
      );
      appSetting = response;
    } on Object catch (e) {
      Log.w('[CommonRepository] Background app setting sync failed', error: e);
    }
  }
}
