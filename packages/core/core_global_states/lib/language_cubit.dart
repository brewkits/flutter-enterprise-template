import 'dart:ui';

import 'package:core_domain/constants/enum/language.dart';
import 'package:core_global_states/common_repository.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

@singleton
class LanguageCubit extends Cubit<Language> {
  LanguageCubit(this._commonRepository) : super(_resolveDeviceLocale());

  final CommonRepository _commonRepository;

  static Language _resolveDeviceLocale() {
    final languageCode = PlatformDispatcher.instance.locale.languageCode;
    return Language.fromCode(languageCode);
  }

  Future<void> getLanguage() async {
    final language = await _commonRepository.getLanguage();
    // Only shown, not written back: it was just read.
    if (language != null) emit(language);
  }

  void setLanguage(Language language) {
    _commonRepository.setLanguage(language);
    emit(language);
  }
}
