import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/app_global_define.dart';
import 'package:flutter_base_core/utils/extension/size_extension.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';

// const fontFamily = "GoogleSans";

// Matches LightTheme.textPrimaryTextColor; the text styles below follow the theme.
const fontApp = TextStyle(color: Color(0xFF111827));

/// [fontApp] in the current theme's text colour. A style that kept the light
/// theme's colour put near-black text on the dark theme's near-black
/// surfaces, in every component that did not name a colour itself.
TextStyle get _themed => fontApp.copyWith(
  color: rootNavigatorKey.currentContext?.theme.textPrimaryTextColor,
);

TextStyle get textHeadingH1 => _themed.copyWith(
  fontSize: 24.ts,
  fontWeight: FontWeight.w700,
  height: 1.33,
  letterSpacing: 0.48,
);

TextStyle get textHeadingH2 => _themed.copyWith(
  fontSize: 20.ts,
  fontWeight: FontWeight.w700,
  height: 1.20,
  letterSpacing: 0.80,
);

TextStyle get textHeadingH3 => _themed.copyWith(
  fontSize: 18.ts,
  fontWeight: FontWeight.w600,
  height: 1.33,
  letterSpacing: 0.36,
);

TextStyle get textContentTitle => _themed.copyWith(
  fontSize: 18.ts,
  height: 1.33,
  letterSpacing: 0.36,
  fontWeight: FontWeight.w400,
);

TextStyle get textContentSubTitle => _themed.copyWith(
  fontSize: 18.ts,
  height: 1.11,
  letterSpacing: 0.36,
  fontWeight: FontWeight.w400,
);

TextStyle get textContentBody => _themed.copyWith(
  fontSize: 16.ts,
  fontWeight: FontWeight.w400,
  height: 1.38,
  letterSpacing: 0.32,
);

TextStyle get textContentBodyEmphasized => _themed.copyWith(
  fontSize: 16.ts,
  fontWeight: FontWeight.w700,
  height: 1.38,
  letterSpacing: 0.32,
);

TextStyle get textContentTextInButton => _themed.copyWith(
  fontSize: 16.ts,
  fontWeight: FontWeight.w400,
  height: 1.25,
  letterSpacing: 0.32,
);

TextStyle get textContentCaption => _themed.copyWith(
  fontSize: 14.ts,
  fontWeight: FontWeight.w400,
  height: 1.29,
  letterSpacing: 0.28,
);

TextStyle get textContentSmall => _themed.copyWith(
  fontSize: 12.ts,
  fontWeight: FontWeight.w400,
  height: 1.33,
  letterSpacing: 0.24,
);

TextStyle get textContentSmallEmphasized => _themed.copyWith(
  fontSize: 12.ts,
  fontWeight: FontWeight.w700,
  height: 1.33,
  letterSpacing: 0.24,
);

TextStyle get textHeadlineRegular => _themed.copyWith(
  fontSize: 17.ts,
  fontWeight: FontWeight.w600,
  height: 1.29,
  letterSpacing: -0.43,
);

TextStyle get textFootnoteRegular => _themed.copyWith(
  fontSize: 13.ts,
  fontWeight: FontWeight.w400,
  height: 1.38,
  letterSpacing: -0.43,
);

TextStyle get textBodyRegular => _themed.copyWith(
  fontSize: 17.ts,
  fontWeight: FontWeight.w400,
  height: 1.38,
  letterSpacing: -0.43,
);

TextStyle get textSubheadlineRegular => _themed.copyWith(
  fontSize: 15.ts,
  fontWeight: FontWeight.w400,
  height: 1.33,
  letterSpacing: -0.23,
);

extension FontWeightExt on TextStyle {
  TextStyle get light => copyWith(fontWeight: FontWeight.w300);

  TextStyle get normal => copyWith(fontWeight: FontWeight.w400);

  TextStyle get medium => copyWith(fontWeight: FontWeight.w500);

  TextStyle get semibold => copyWith(fontWeight: FontWeight.w600);

  TextStyle get bold => copyWith(fontWeight: FontWeight.w700);
}

extension FontColorExt on TextStyle {
  TextStyle get onDarkColor =>
      copyWith(color: rootNavigatorKey.currentContext?.theme.textOnDarkColor);

  TextStyle get primaryColor =>
      copyWith(color: rootNavigatorKey.currentContext?.theme.primaryColor);

  TextStyle get severityNegativeColor => copyWith(
    color: rootNavigatorKey.currentContext?.theme.severityNegativeColor,
  );

  TextStyle get textSecondaryColor => copyWith(
    color: rootNavigatorKey.currentContext?.theme.textSecondaryTextColor,
  );

  TextStyle get tertiaryColor =>
      copyWith(color: rootNavigatorKey.currentContext?.theme.textTertiaryColor);

  TextStyle get textPrimaryTextColor => copyWith(
    color: rootNavigatorKey.currentContext?.theme.textPrimaryTextColor,
  );

  TextStyle get backgroundPrimaryBackgroundColor => copyWith(
    color:
        rootNavigatorKey.currentContext?.theme.backgroundPrimaryBackgroundColor,
  );

  TextStyle get utilityNegativeColor => copyWith(
    color: rootNavigatorKey.currentContext?.theme.utilityNegativeColor,
  );

  TextStyle get buttonPrimaryColor => copyWith(
    color: rootNavigatorKey.currentContext?.theme.buttonPrimaryColor,
  );

  TextStyle get secondaryColor => copyWith(
    color: rootNavigatorKey.currentContext?.theme.textSecondaryTextColor,
  );

  TextStyle get utilityInfoColor =>
      copyWith(color: rootNavigatorKey.currentContext?.theme.utilityInfoColor);

  TextStyle get placeHolder =>
      copyWith(color: rootNavigatorKey.currentContext?.theme.textPlaceholder);

  TextStyle get utilityDisableColor => copyWith(
    color: rootNavigatorKey.currentContext?.theme.utilityDisabledColor,
  );

  TextStyle get textInputColor =>
      copyWith(color: rootNavigatorKey.currentContext?.theme.textInputColor);

  TextStyle get textColorOnPrimaryColor => copyWith(
    color: rootNavigatorKey.currentContext?.theme.textColorOnPrimaryColor,
  );

  TextStyle get textOnLightColor =>
      copyWith(color: rootNavigatorKey.currentContext?.theme.textOnLightColor);

  TextStyle get textDisabledTextColor => copyWith(
    color: rootNavigatorKey.currentContext?.theme.textDisabledTextColor,
  );
}
