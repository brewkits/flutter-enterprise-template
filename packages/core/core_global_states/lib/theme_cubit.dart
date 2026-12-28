import 'package:core_domain/constants/enum/app_theme.dart';
import 'package:core_global_states/common_repository.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

@singleton
class ThemeCubit extends Cubit<AppTheme> {
  ThemeCubit(this._commonRepository) : super(AppTheme.light);
  final CommonRepository _commonRepository;

  Future<void> getTheme() async {
    // Only shown, not written back: it was just read.
    emit(await _commonRepository.getTheme());
  }

  void setTheme(AppTheme theme) {
    _commonRepository.setTheme(theme);
    emit(theme);
  }
}
