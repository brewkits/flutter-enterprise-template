import 'package:core_domain/constants/enum/app_theme.dart';
import 'package:core_domain/constants/enum/language.dart';

abstract class CommonRepository {
  Future<void> setTheme(AppTheme theme);
  Future<AppTheme> getTheme();
  Future<void> setLanguage(Language language);
  Future<Language?> getLanguage();
  Future<void> getAppSetting();
}
