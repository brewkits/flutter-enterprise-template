import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:injectable/injectable.dart';

part 'config_state.dart';
part 'config_cubit.freezed.dart';

@lazySingleton
class ConfigCubit extends Cubit<ConfigState> {
  ConfigCubit() : super(const ConfigState());

  void updateSentryDsn(String? dsn) {
    emit(state.copyWith(sentryDsn: dsn));
  }

  void updateOtaManifestUrl(String url) {
    emit(state.copyWith(otaManifestUrl: url));
  }
}
