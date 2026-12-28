import 'package:core_domain/config/core_global.dart';
import 'package:core_domain/config/environment.dart';
import 'package:core_domain/constants/enum/language.dart';
import 'package:core_domain/domain/app_setting.dart';
import 'package:core_domain/storage/storage_key.dart';
import 'package:core_network/app_setting_remote_data_source.dart';
import 'package:core_network/common_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_base_testing/flutter_base_testing.dart';
import 'package:flutter_test/flutter_test.dart';

class _Env extends Fake implements IEnvironment {
  @override
  Flavor get flavor => Flavor.dev;
  @override
  AppSetting toAppSetting() => AppSetting(numberFileAttach: 10, cloudFrontUrl: 'https://built-in');
}

void main() {
  late InMemoryLocalStorage storage;
  late CommonRepositoryImpl repository;
  Object? answer;
  var status = 200;

  setUp(() {
    environment = _Env();
    storage = InMemoryLocalStorage();
    status = 200;
    answer = {
      'data': [{'key': 'number_file_attach', 'value': '3'}],
    };
    repository = CommonRepositoryImpl(
      storage,
      AppSettingRemoteDataSource(StubRestClient((r) => Response(requestOptions: r, statusCode: status, data: answer))),
    );
  });

  test('theme and language are kept', () async {
    expect(await repository.getLanguage(), isNull);
    await repository.setLanguage(Language.vietnamese);
    expect(await repository.getLanguage(), Language.vietnamese);
    final theme = await repository.getTheme();
    await repository.setTheme(theme);
    expect(await repository.getTheme(), theme);
  });

  test("starts with the values at hand and takes the server's when they come", () async {
    await repository.getAppSetting();
    expect(appSetting.numberFileAttach, 10);
    await pumpEventQueue();
    expect(appSetting.numberFileAttach, 3);
    expect(appSetting.cloudFrontUrl, 'https://built-in');

    // Next start, offline: the last known values.
    status = 503;
    await repository.getAppSetting();
    expect(appSetting.numberFileAttach, 3);
    await pumpEventQueue();
    expect(appSetting.numberFileAttach, 3);
  });

  test('a saved value or an answer of another shape does not stop the start', () async {
    for (final saved in ['{', '[1,2]', '{"number_file_attach": {}}']) {
      await storage.write(StorageKey.appSetting, saved);
      answer = {'data': 'not a list'};
      await repository.getAppSetting();
      await pumpEventQueue();
      expect(appSetting, isNotNull, reason: saved);
    }
  });
}
