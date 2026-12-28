import 'package:core_domain/config/environment.dart';
import 'package:core_domain/domain/app_setting.dart';

/// Internal storage for global environment.
IEnvironment? _environment;

/// Global variable storing current environment information.
/// Initialized in main.dart.
IEnvironment get environment {
  if (_environment == null) {
    throw StateError(
      'Environment accessed before initialization. '
      'Ensure _configEnvironment() is called in main() before any access.',
    );
  }
  return _environment!;
}

set environment(IEnvironment value) => _environment = value;

/// Internal storage for application settings.
AppSetting? _appSetting;

/// Global variable storing application settings.
AppSetting get appSetting {
  if (_appSetting == null) {
    throw StateError(
      'AppSetting accessed before initialization. '
      'Ensure setupDI() is completed in main() before any access.',
    );
  }
  return _appSetting!;
}

set appSetting(AppSetting value) => _appSetting = value;
