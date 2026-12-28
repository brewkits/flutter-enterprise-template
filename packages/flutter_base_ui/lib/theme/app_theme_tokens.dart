import 'dart:ui';

/// [AppThemeTokens] defines the unified design language of the application.
/// It includes Colors, Spacing, and Radius tokens to ensure scalability and consistency.
abstract class AppThemeTokens {
  ///
  /// rule create field name is: [group][name]Color or [group][name]
  ///

  // ── Layout Tokens ────────────────────────────────────────────────────────
  // Standard spacing system (4px grid based)
  abstract double spacingNone; // 0
  abstract double spacingXS; // 4
  abstract double spacingS; // 8
  abstract double spacingM; // 16
  abstract double spacingL; // 24
  abstract double spacingXL; // 32
  abstract double spacingXXL; // 48

  // Standard radius system
  abstract double radiusNone; // 0
  abstract double radiusS; // 4
  abstract double radiusM; // 8
  abstract double radiusL; // 12
  abstract double radiusXL; // 16
  abstract double radiusFull; // 999

  // ── Color Tokens ─────────────────────────────────────────────────────────
  // primary
  abstract Color primaryHoverColor;
  abstract Color primaryColor;

  // text
  abstract Color textPrimaryTextColor;
  abstract Color textSecondaryTextColor;
  abstract Color textColorOnInvertColor;
  abstract Color textColorOnPrimaryColor;
  abstract Color textDisabledTextColor;
  abstract Color textOnLightColor;
  abstract Color textOnDarkColor;
  abstract Color textTertiaryColor;
  abstract Color textInputColor;
  abstract Color textPlaceholder;
  abstract Color textBrandTextColor;

  // utility
  abstract Color utilityUiBorderColor;
  abstract Color utilityLayoutBorderColor;
  abstract Color utilityPlaceHolderColor;
  abstract Color utilityIconColor;
  abstract Color utilityLinkColor;
  abstract Color utilityFixedDarkColor;
  abstract Color utilityFixedLightColor;
  abstract Color utilityNegativeColor;
  abstract Color utilityDisabledColor;
  abstract Color utilityDisabledBackgroundColor;
  abstract Color utilityPositiveColor;
  abstract Color utilityPositiveFocusColor;
  abstract Color utilityPositiveBackgroundColor;
  abstract Color utilityNegativeFocusColor;
  abstract Color utilityNegativeBackgroundColor;
  abstract Color utilityWarningColor;
  abstract Color utilityWarningFocusColor;
  abstract Color utilityWarningBackgroundColor;
  abstract Color utilityInfoColor;
  abstract Color utilityInfoFocusColor;
  abstract Color utilityInfoBackgroundColor;

  // background
  abstract Color backgroundInvertedColorBackgroundColor;
  abstract Color backgroundPrimaryBackgroundColor;
  abstract Color backgroundPrimaryBackgroundHoverColor;
  abstract Color backgroundSecondaryBackgroundColor;
  abstract Color backgroundAllGreyBackgroundColor;
  abstract Color backgroundUiBackgroundColor;
  abstract Color backgroundDisabledBackgroundColor;
  abstract Color backgroundPrimarySurfaceColor;

  // severity
  abstract Color severityPositiveColor;
  abstract Color severityPositiveColorHover;
  abstract Color severityPositiveColorBackgroundColor;
  abstract Color severityNegativeColor;
  abstract Color severityNegativeColorHoverColor;
  abstract Color severityNegativeColorSelectedColor;
  abstract Color severityWarningColor;
  abstract Color severityWarningColorHoverColor;
  abstract Color severityWarningColorSelectedColor;

  // button
  abstract Color buttonSecondaryColor;
  abstract Color buttonPrimaryColor;
  abstract Color buttonSecondaryFocusColor;
  abstract Color buttonPrimaryFocusColor;

  // shadow
  abstract Color shadowBaseColor;
  abstract Color shadowSmallColor;

  // surface
  abstract Color surfaceSubBackgroundColor;
  abstract Color surfaceDisabledColor;
}
