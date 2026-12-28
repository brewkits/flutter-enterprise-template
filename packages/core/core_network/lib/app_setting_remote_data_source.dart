import 'package:core_domain/config/core_global.dart';
import 'package:core_domain/domain/app_setting.dart';
import 'package:core_network/api_constants.dart';
import 'package:core_network_api/base_remote_data_source.dart';
import 'package:injectable/injectable.dart';

@lazySingleton
class AppSettingRemoteDataSource extends BaseRemoteDataSource {
  AppSettingRemoteDataSource(super.restClient);

  Future<AppSetting> getAppSettings() async {
    final response = await get(ApiConstants.appSettings, cacheOffline: true);
    // Keys the server does not send keep the build's configured values.
    return AppSetting.fromListFields(
      (response.data as List<dynamic>?) ?? [],
      defaults: environment.toAppSetting(),
    );
  }
}
