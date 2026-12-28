import 'package:flutter_base_core/constants/environment_validator.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_ui/theme/app_theme_data.dart';
import 'package:flutter_base_ui/theme/light_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:{{app_name}}/{{app_name}}_extensions.dart';

void main() {
  test('its environment passes the base validation', () {
    final env = {{app_name.camelCase()}}Extensions.environment!();
    expect(env.flavor, Flavor.dev);
    expect(() => EnvironmentValidator.validate(env), returnsNormally);
  });

  test('text on its brand colour can be read', () {
    final theme = {{app_name.camelCase()}}Extensions.theme!(AppTheme.light, LightTheme.self());
    expect(AppThemeData.contrast(theme.onPrimaryColor, theme.primaryColor), greaterThanOrEqualTo(4.5));
  });

  test('it brings its settings to the background sync', () {
    expect({{app_name.camelCase()}}Extensions.backgroundSync, same({{app_name.camelCase()}}BackgroundSync));
  });
}
