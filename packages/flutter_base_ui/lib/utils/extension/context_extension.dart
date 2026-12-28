import 'package:flutter/material.dart';
import 'package:flutter_base_ui/theme/app_theme_data.dart';
import 'package:flutter_base_ui/theme/light_theme.dart';

extension ContextExtension on BuildContext {
  AppThemeData get theme {
    return Theme.of(this).extension<AppThemeData>() ?? LightTheme.self();
  }
}
