enum AppTheme { light, dark }

AppTheme toAppTheme(String? themeName) {
  final lowerThemeString = themeName?.toLowerCase();
  for (final theme in AppTheme.values) {
    if (theme.name == lowerThemeString) {
      return theme;
    }
  }
  return AppTheme.light;
}
