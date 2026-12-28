part of 'config_cubit.dart';

@freezed
abstract class ConfigState with _$ConfigState {
  const factory ConfigState({
    String? sentryDsn,
    @Default('https://ota.yourapp.com/manifest.json') String otaManifestUrl,
  }) = _ConfigState;
}
