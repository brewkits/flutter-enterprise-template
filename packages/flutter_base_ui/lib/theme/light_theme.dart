import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_base_ui/theme/app_theme_data.dart';

class LightTheme extends AppThemeData {
  LightTheme({
    required this.primaryColor,
    required this.primaryHoverColor,
    required this.textPrimaryTextColor,
    required this.textSecondaryTextColor,
    required this.textColorOnInvertColor,
    required this.textColorOnPrimaryColor,
    required this.textDisabledTextColor,
    required this.textTertiaryColor,
    required this.textPlaceholder,
    required this.utilityUiBorderColor,
    required this.utilityLayoutBorderColor,
    required this.utilityPlaceHolderColor,
    required this.utilityIconColor,
    required this.utilityLinkColor,
    required this.utilityFixedDarkColor,
    required this.utilityFixedLightColor,
    required this.utilityNegativeColor,
    required this.backgroundInvertedColorBackgroundColor,
    required this.backgroundPrimaryBackgroundColor,
    required this.backgroundPrimaryBackgroundHoverColor,
    required this.backgroundSecondaryBackgroundColor,
    required this.backgroundAllGreyBackgroundColor,
    required this.backgroundUiBackgroundColor,
    required this.backgroundDisabledBackgroundColor,
    required this.backgroundPrimarySurfaceColor,
    required this.severityPositiveColor,
    required this.severityPositiveColorHover,
    required this.severityPositiveColorBackgroundColor,
    required this.severityNegativeColor,
    required this.severityNegativeColorHoverColor,
    required this.severityNegativeColorSelectedColor,
    required this.severityWarningColor,
    required this.severityWarningColorHoverColor,
    required this.severityWarningColorSelectedColor,
    required this.buttonSecondaryColor,
    required this.buttonPrimaryColor,
    required this.buttonPrimaryFocusColor,
    required this.buttonSecondaryFocusColor,
    required this.textOnLightColor,
    required this.textOnDarkColor,
    required this.shadowBaseColor,
    required this.shadowSmallColor,
    required this.surfaceSubBackgroundColor,
    required this.surfaceDisabledColor,
    required this.textInputColor,
    required this.utilityDisabledColor,
    required this.utilityDisabledBackgroundColor,
    required this.utilityPositiveColor,
    required this.utilityPositiveFocusColor,
    required this.utilityPositiveBackgroundColor,
    required this.utilityNegativeFocusColor,
    required this.utilityNegativeBackgroundColor,
    required this.utilityWarningColor,
    required this.utilityWarningFocusColor,
    required this.utilityWarningBackgroundColor,
    required this.utilityInfoColor,
    required this.utilityInfoFocusColor,
    required this.utilityInfoBackgroundColor,
    // Layout tokens
    required this.spacingNone,
    required this.spacingXS,
    required this.spacingS,
    required this.spacingM,
    required this.spacingL,
    required this.spacingXL,
    required this.spacingXXL,
    required this.radiusNone,
    required this.radiusS,
    required this.radiusM,
    required this.radiusL,
    required this.radiusXL,
    required this.radiusFull,
  });
  LightTheme.self();

  @override
  AppThemeData copyWith({
    Color? primaryColor,
    Color? primaryHoverColor,
    Color? primaryTextColor,
    Color? secondaryTextColor,
    Color? textColorOnInvert,
    Color? textColorOnPrimary,
    Color? disabledTextColor,
    Color? textTertiaryColor,
    Color? textInputColor,
    Color? textPlaceholder,
    Color? uiBorderColor,
    Color? layoutBorderColor,
    Color? placeHolderColor,
    Color? iconColor,
    Color? linkColor,
    Color? fixedDarkColor,
    Color? fixedLightColor,
    Color? utilityNegativeColor,
    Color? invertedColorBackground,
    Color? primaryBackgroundColor,
    Color? primaryBackgroundHoverColor,
    Color? secondaryBackgroundColor,
    Color? allGreyBackgroundColor,
    Color? uiBackgroundColor,
    Color? disabledBackgroundColor,
    Color? primarySurfaceColor,
    Color? surfaceSubBackgroundColor,
    Color? positiveColor,
    Color? positiveColorHover,
    Color? positiveColorBackground,
    Color? negativeColor,
    Color? negativeColorHover,
    Color? negativeColorSelected,
    Color? warningColor,
    Color? warningColorHover,
    Color? warningColorSelected,
    Color? buttonSecondaryColor,
    Color? buttonPrimaryColor,
    Color? buttonPrimaryFocusColor,
    Color? buttonSecondaryFocusColor,
    Color? onLightColor,
    Color? textOnDarkColor,
    Color? shadowBaseColor,
    Color? shadowSmallColor,
    Color? surfaceDisabledColor,
    Color? utilityDisabledColor,
    Color? utilityDisabledBackgroundColor,
    Color? utilityPositiveColor,
    Color? utilityPositiveFocusColor,
    Color? utilityPositiveBackgroundColor,
    Color? utilityNegativeFocusColor,
    Color? utilityNegativeBackgroundColor,
    Color? utilityWarningColor,
    Color? utilityWarningFocusColor,
    Color? utilityWarningBackgroundColor,
    Color? utilityInfoColor,
    Color? utilityInfoFocusColor,
    Color? utilityInfoBackgroundColor,
    // Layout tokens
    double? spacingNone,
    double? spacingXS,
    double? spacingS,
    double? spacingM,
    double? spacingL,
    double? spacingXL,
    double? spacingXXL,
    double? radiusNone,
    double? radiusS,
    double? radiusM,
    double? radiusL,
    double? radiusXL,
    double? radiusFull,
  }) {
    return LightTheme(
      primaryColor: primaryColor ?? this.primaryColor,
      primaryHoverColor: primaryHoverColor ?? this.primaryHoverColor,
      textPrimaryTextColor: primaryTextColor ?? textPrimaryTextColor,
      textSecondaryTextColor: secondaryTextColor ?? textSecondaryTextColor,
      textColorOnInvertColor: textColorOnInvert ?? textColorOnInvertColor,
      textColorOnPrimaryColor: textColorOnPrimary ?? textColorOnPrimaryColor,
      textDisabledTextColor: disabledTextColor ?? textDisabledTextColor,
      textTertiaryColor: textTertiaryColor ?? this.textTertiaryColor,
      textInputColor: textInputColor ?? this.textInputColor,
      textPlaceholder: textPlaceholder ?? this.textPlaceholder,
      utilityUiBorderColor: uiBorderColor ?? utilityUiBorderColor,
      utilityLayoutBorderColor: layoutBorderColor ?? utilityLayoutBorderColor,
      utilityPlaceHolderColor: placeHolderColor ?? utilityPlaceHolderColor,
      utilityIconColor: iconColor ?? utilityIconColor,
      utilityLinkColor: linkColor ?? utilityLinkColor,
      utilityFixedDarkColor: fixedDarkColor ?? utilityFixedDarkColor,
      utilityFixedLightColor: fixedLightColor ?? utilityFixedLightColor,
      utilityNegativeColor: utilityNegativeColor ?? this.utilityNegativeColor,
      backgroundInvertedColorBackgroundColor:
          invertedColorBackground ?? backgroundInvertedColorBackgroundColor,
      backgroundPrimaryBackgroundColor:
          primaryBackgroundColor ?? backgroundPrimaryBackgroundColor,
      backgroundPrimaryBackgroundHoverColor:
          primaryBackgroundHoverColor ?? backgroundPrimaryBackgroundHoverColor,
      backgroundSecondaryBackgroundColor:
          secondaryBackgroundColor ?? backgroundSecondaryBackgroundColor,
      backgroundAllGreyBackgroundColor:
          allGreyBackgroundColor ?? backgroundAllGreyBackgroundColor,
      backgroundUiBackgroundColor:
          uiBackgroundColor ?? backgroundUiBackgroundColor,
      backgroundDisabledBackgroundColor:
          disabledBackgroundColor ?? backgroundDisabledBackgroundColor,
      backgroundPrimarySurfaceColor:
          primarySurfaceColor ?? backgroundPrimarySurfaceColor,
      surfaceSubBackgroundColor:
          surfaceSubBackgroundColor ?? this.surfaceSubBackgroundColor,
      severityPositiveColor: positiveColor ?? severityPositiveColor,
      severityPositiveColorHover:
          positiveColorHover ?? severityPositiveColorHover,
      severityPositiveColorBackgroundColor:
          positiveColorBackground ?? severityPositiveColorBackgroundColor,
      severityNegativeColor: negativeColor ?? severityNegativeColor,
      severityNegativeColorHoverColor:
          negativeColorHover ?? severityNegativeColorHoverColor,
      severityNegativeColorSelectedColor:
          negativeColorSelected ?? severityNegativeColorSelectedColor,
      severityWarningColor: warningColor ?? severityWarningColor,
      severityWarningColorHoverColor:
          warningColorHover ?? severityWarningColorHoverColor,
      severityWarningColorSelectedColor:
          warningColorSelected ?? severityWarningColorSelectedColor,
      buttonSecondaryColor: buttonSecondaryColor ?? this.buttonSecondaryColor,
      buttonPrimaryColor: buttonPrimaryColor ?? this.buttonPrimaryColor,
      buttonPrimaryFocusColor:
          buttonPrimaryFocusColor ?? this.buttonPrimaryFocusColor,
      buttonSecondaryFocusColor:
          buttonSecondaryFocusColor ?? this.buttonSecondaryFocusColor,
      textOnLightColor: onLightColor ?? textOnLightColor,
      textOnDarkColor: textOnDarkColor ?? this.textOnDarkColor,
      shadowBaseColor: shadowBaseColor ?? this.shadowBaseColor,
      shadowSmallColor: shadowSmallColor ?? this.shadowSmallColor,
      surfaceDisabledColor: surfaceDisabledColor ?? this.surfaceDisabledColor,
      utilityDisabledColor: utilityDisabledColor ?? this.utilityDisabledColor,
      utilityDisabledBackgroundColor:
          utilityDisabledBackgroundColor ?? this.utilityDisabledBackgroundColor,
      utilityPositiveColor: utilityPositiveColor ?? this.utilityPositiveColor,
      utilityPositiveFocusColor:
          utilityPositiveFocusColor ?? this.utilityPositiveFocusColor,
      utilityPositiveBackgroundColor:
          utilityPositiveBackgroundColor ?? this.utilityPositiveBackgroundColor,
      utilityNegativeFocusColor:
          utilityNegativeFocusColor ?? this.utilityNegativeFocusColor,
      utilityNegativeBackgroundColor:
          utilityNegativeBackgroundColor ?? this.utilityNegativeBackgroundColor,
      utilityWarningColor: utilityWarningColor ?? this.utilityWarningColor,
      utilityWarningFocusColor:
          utilityWarningFocusColor ?? this.utilityWarningFocusColor,
      utilityWarningBackgroundColor:
          utilityWarningBackgroundColor ?? this.utilityWarningBackgroundColor,
      utilityInfoColor: utilityInfoColor ?? this.utilityInfoColor,
      utilityInfoFocusColor:
          utilityInfoFocusColor ?? this.utilityInfoFocusColor,
      utilityInfoBackgroundColor:
          utilityInfoBackgroundColor ?? this.utilityInfoBackgroundColor,
      // Layout tokens
      spacingNone: spacingNone ?? this.spacingNone,
      spacingXS: spacingXS ?? this.spacingXS,
      spacingS: spacingS ?? this.spacingS,
      spacingM: spacingM ?? this.spacingM,
      spacingL: spacingL ?? this.spacingL,
      spacingXL: spacingXL ?? this.spacingXL,
      spacingXXL: spacingXXL ?? this.spacingXXL,
      radiusNone: radiusNone ?? this.radiusNone,
      radiusS: radiusS ?? this.radiusS,
      radiusM: radiusM ?? this.radiusM,
      radiusL: radiusL ?? this.radiusL,
      radiusXL: radiusXL ?? this.radiusXL,
      radiusFull: radiusFull ?? this.radiusFull,
    );
  }

  @override
  ThemeExtension<AppThemeData> lerp(
    covariant ThemeExtension<AppThemeData>? other,
    double t,
  ) {
    if (other is! AppThemeData) {
      return this;
    }
    return LightTheme(
      primaryColor: Color.lerp(primaryColor, other.primaryColor, t)!,
      primaryHoverColor: Color.lerp(
        primaryHoverColor,
        other.primaryHoverColor,
        t,
      )!,
      textPrimaryTextColor: Color.lerp(
        textPrimaryTextColor,
        other.textPrimaryTextColor,
        t,
      )!,
      textSecondaryTextColor: Color.lerp(
        textSecondaryTextColor,
        other.textSecondaryTextColor,
        t,
      )!,
      textColorOnInvertColor: Color.lerp(
        textColorOnInvertColor,
        other.textColorOnInvertColor,
        t,
      )!,
      textColorOnPrimaryColor: Color.lerp(
        textColorOnPrimaryColor,
        other.textColorOnPrimaryColor,
        t,
      )!,
      textDisabledTextColor: Color.lerp(
        textDisabledTextColor,
        other.textDisabledTextColor,
        t,
      )!,
      textTertiaryColor: Color.lerp(
        textTertiaryColor,
        other.textTertiaryColor,
        t,
      )!,
      textInputColor: Color.lerp(textInputColor, other.textInputColor, t)!,
      textPlaceholder: Color.lerp(textPlaceholder, other.textPlaceholder, t)!,
      utilityUiBorderColor: Color.lerp(
        utilityUiBorderColor,
        other.utilityUiBorderColor,
        t,
      )!,
      utilityLayoutBorderColor: Color.lerp(
        utilityLayoutBorderColor,
        other.utilityLayoutBorderColor,
        t,
      )!,
      utilityPlaceHolderColor: Color.lerp(
        utilityPlaceHolderColor,
        other.utilityPlaceHolderColor,
        t,
      )!,
      utilityIconColor: Color.lerp(
        utilityIconColor,
        other.utilityIconColor,
        t,
      )!,
      utilityLinkColor: Color.lerp(
        utilityLinkColor,
        other.utilityLinkColor,
        t,
      )!,
      utilityFixedDarkColor: Color.lerp(
        utilityFixedDarkColor,
        other.utilityFixedDarkColor,
        t,
      )!,
      utilityFixedLightColor: Color.lerp(
        utilityFixedLightColor,
        other.utilityFixedLightColor,
        t,
      )!,
      utilityNegativeColor: Color.lerp(
        utilityNegativeColor,
        other.utilityNegativeColor,
        t,
      )!,
      backgroundInvertedColorBackgroundColor: Color.lerp(
        backgroundInvertedColorBackgroundColor,
        other.backgroundInvertedColorBackgroundColor,
        t,
      )!,
      backgroundPrimaryBackgroundColor: Color.lerp(
        backgroundPrimaryBackgroundColor,
        other.backgroundPrimaryBackgroundColor,
        t,
      )!,
      backgroundPrimaryBackgroundHoverColor: Color.lerp(
        backgroundPrimaryBackgroundHoverColor,
        other.backgroundPrimaryBackgroundHoverColor,
        t,
      )!,
      backgroundSecondaryBackgroundColor: Color.lerp(
        backgroundSecondaryBackgroundColor,
        other.backgroundSecondaryBackgroundColor,
        t,
      )!,
      backgroundAllGreyBackgroundColor: Color.lerp(
        backgroundAllGreyBackgroundColor,
        other.backgroundAllGreyBackgroundColor,
        t,
      )!,
      backgroundUiBackgroundColor: Color.lerp(
        backgroundUiBackgroundColor,
        other.backgroundUiBackgroundColor,
        t,
      )!,
      backgroundDisabledBackgroundColor: Color.lerp(
        backgroundDisabledBackgroundColor,
        other.backgroundDisabledBackgroundColor,
        t,
      )!,
      backgroundPrimarySurfaceColor: Color.lerp(
        backgroundPrimarySurfaceColor,
        other.backgroundPrimarySurfaceColor,
        t,
      )!,
      surfaceSubBackgroundColor: Color.lerp(
        surfaceSubBackgroundColor,
        other.surfaceSubBackgroundColor,
        t,
      )!,
      severityPositiveColor: Color.lerp(
        severityPositiveColor,
        other.severityPositiveColor,
        t,
      )!,
      severityPositiveColorHover: Color.lerp(
        severityPositiveColorHover,
        other.severityPositiveColorHover,
        t,
      )!,
      severityPositiveColorBackgroundColor: Color.lerp(
        severityPositiveColorBackgroundColor,
        other.severityPositiveColorBackgroundColor,
        t,
      )!,
      severityNegativeColor: Color.lerp(
        severityNegativeColor,
        other.severityNegativeColor,
        t,
      )!,
      severityNegativeColorHoverColor: Color.lerp(
        severityNegativeColorHoverColor,
        other.severityNegativeColorHoverColor,
        t,
      )!,
      severityNegativeColorSelectedColor: Color.lerp(
        severityNegativeColorSelectedColor,
        other.severityNegativeColorSelectedColor,
        t,
      )!,
      severityWarningColor: Color.lerp(
        severityWarningColor,
        other.severityWarningColor,
        t,
      )!,
      severityWarningColorHoverColor: Color.lerp(
        severityWarningColorHoverColor,
        other.severityWarningColorHoverColor,
        t,
      )!,
      severityWarningColorSelectedColor: Color.lerp(
        severityWarningColorSelectedColor,
        other.severityWarningColorSelectedColor,
        t,
      )!,
      buttonSecondaryColor: Color.lerp(
        buttonSecondaryColor,
        other.buttonSecondaryColor,
        t,
      )!,
      buttonPrimaryColor: Color.lerp(
        buttonPrimaryColor,
        other.buttonPrimaryColor,
        t,
      )!,
      buttonPrimaryFocusColor: Color.lerp(
        buttonPrimaryFocusColor,
        other.buttonPrimaryFocusColor,
        t,
      )!,
      buttonSecondaryFocusColor: Color.lerp(
        buttonSecondaryFocusColor,
        other.buttonSecondaryFocusColor,
        t,
      )!,
      textOnLightColor: Color.lerp(
        textOnLightColor,
        other.textOnLightColor,
        t,
      )!,
      textOnDarkColor: Color.lerp(textOnDarkColor, other.textOnDarkColor, t)!,
      shadowBaseColor: Color.lerp(shadowBaseColor, other.shadowBaseColor, t)!,
      shadowSmallColor: Color.lerp(
        shadowSmallColor,
        other.shadowSmallColor,
        t,
      )!,
      surfaceDisabledColor: Color.lerp(
        surfaceDisabledColor,
        other.surfaceDisabledColor,
        t,
      )!,
      utilityDisabledColor: Color.lerp(
        utilityDisabledColor,
        other.utilityDisabledColor,
        t,
      )!,
      utilityDisabledBackgroundColor: Color.lerp(
        utilityDisabledBackgroundColor,
        other.utilityDisabledBackgroundColor,
        t,
      )!,
      utilityPositiveColor: Color.lerp(
        utilityPositiveColor,
        other.utilityPositiveColor,
        t,
      )!,
      utilityPositiveFocusColor: Color.lerp(
        utilityPositiveFocusColor,
        other.utilityPositiveFocusColor,
        t,
      )!,
      utilityPositiveBackgroundColor: Color.lerp(
        utilityPositiveBackgroundColor,
        other.utilityPositiveBackgroundColor,
        t,
      )!,
      utilityNegativeFocusColor: Color.lerp(
        utilityNegativeFocusColor,
        other.utilityNegativeFocusColor,
        t,
      )!,
      utilityNegativeBackgroundColor: Color.lerp(
        utilityNegativeBackgroundColor,
        other.utilityNegativeBackgroundColor,
        t,
      )!,
      utilityWarningColor: Color.lerp(
        utilityWarningColor,
        other.utilityWarningColor,
        t,
      )!,
      utilityWarningFocusColor: Color.lerp(
        utilityWarningFocusColor,
        other.utilityWarningFocusColor,
        t,
      )!,
      utilityWarningBackgroundColor: Color.lerp(
        utilityWarningBackgroundColor,
        other.utilityWarningBackgroundColor,
        t,
      )!,
      utilityInfoColor: Color.lerp(
        utilityInfoColor,
        other.utilityInfoColor,
        t,
      )!,
      utilityInfoFocusColor: Color.lerp(
        utilityInfoFocusColor,
        other.utilityInfoFocusColor,
        t,
      )!,
      utilityInfoBackgroundColor: Color.lerp(
        utilityInfoBackgroundColor,
        other.utilityInfoBackgroundColor,
        t,
      )!,
      // Layout tokens lerp
      spacingNone: lerpDouble(spacingNone, other.spacingNone, t)!,
      spacingXS: lerpDouble(spacingXS, other.spacingXS, t)!,
      spacingS: lerpDouble(spacingS, other.spacingS, t)!,
      spacingM: lerpDouble(spacingM, other.spacingM, t)!,
      spacingL: lerpDouble(spacingL, other.spacingL, t)!,
      spacingXL: lerpDouble(spacingXL, other.spacingXL, t)!,
      spacingXXL: lerpDouble(spacingXXL, other.spacingXXL, t)!,
      radiusNone: lerpDouble(radiusNone, other.radiusNone, t)!,
      radiusS: lerpDouble(radiusS, other.radiusS, t)!,
      radiusM: lerpDouble(radiusM, other.radiusM, t)!,
      radiusL: lerpDouble(radiusL, other.radiusL, t)!,
      radiusXL: lerpDouble(radiusXL, other.radiusXL, t)!,
      radiusFull: lerpDouble(radiusFull, other.radiusFull, t)!,
    );
  }

  @override
  AppTheme theme = AppTheme.light;

  @override
  Color primaryColor = const Color(0xFF1767D2);

  @override
  Color primaryHoverColor = const Color(0xFF2450B8);

  @override
  Color textPrimaryTextColor = const Color(0xFF111827);

  @override
  Color textSecondaryTextColor = const Color(0xFF3F4450);

  @override
  Color textColorOnInvertColor = const Color(0xFF323338);

  @override
  Color textColorOnPrimaryColor = const Color(0xFFFFFFFF);

  @override
  Color textDisabledTextColor = const Color(0x60323338);

  @override
  Color textTertiaryColor = const Color(0xFF666A73);

  @override
  Color textInputColor = const Color(0xFF6C7079);

  @override
  Color textPlaceholder = const Color(0xFF6C7079);

  @override
  Color textBrandTextColor = const Color(0xFF1767D2);

  @override
  Color utilityUiBorderColor = const Color(0xFFDADCE0);

  @override
  Color utilityLayoutBorderColor = const Color(0xFFD0D4E4);
  @override
  Color utilityPlaceHolderColor = const Color(0xFF676779);

  @override
  Color utilityIconColor = const Color(0xFF676779);

  @override
  Color utilityLinkColor = const Color(0xFF1F76C2);

  @override
  Color utilityFixedDarkColor = const Color(0xFF111111);

  @override
  Color utilityFixedLightColor = const Color(0xFF323338);

  @override
  Color utilityNegativeColor = const Color(0xFFC62828);

  @override
  Color backgroundInvertedColorBackgroundColor = const Color(0xFF323338);

  @override
  Color backgroundPrimaryBackgroundColor = const Color(0xFFFFFFFF);

  @override
  Color backgroundPrimaryBackgroundHoverColor = const Color(0x19676879);

  @override
  Color backgroundSecondaryBackgroundColor = const Color(0xFF323338);

  @override
  Color backgroundAllGreyBackgroundColor = const Color(0xFFF6F7FB);

  @override
  Color backgroundUiBackgroundColor = const Color(0xFFE7E9EF);

  @override
  Color backgroundDisabledBackgroundColor = const Color(0xFFECEDF5);

  @override
  Color backgroundPrimarySurfaceColor = const Color(0xFFECEFF8);

  @override
  Color surfaceSubBackgroundColor = const Color(0xFFF1F1F2);

  @override
  Color severityPositiveColor = const Color(0xFF58B58E);

  @override
  Color severityPositiveColorHover = const Color(0xFF268D60);

  @override
  Color severityPositiveColorBackgroundColor = const Color(0xFFE5F0EC);

  @override
  Color severityNegativeColor = const Color(0xFFC32840);

  @override
  Color severityNegativeColorHoverColor = const Color(0xFFA61E34);

  @override
  Color severityNegativeColorSelectedColor = const Color(0xFFF5E2E5);

  @override
  Color severityWarningColor = const Color(0xFFFAC95F);

  @override
  Color severityWarningColorHoverColor = const Color(0xFFF3BA5D);

  @override
  Color severityWarningColorSelectedColor = const Color(0xFFF7EDCC);

  @override
  Color buttonSecondaryColor = const Color(0xFFEAEAEA);

  @override
  Color textOnLightColor = const Color(0xFF263445);

  @override
  Color buttonPrimaryColor = const Color(0xFF1767D2);

  @override
  Color buttonPrimaryFocusColor = const Color(0xFFFFFFFF);

  @override
  Color buttonSecondaryFocusColor = const Color(0xFF111827);

  @override
  Color textOnDarkColor = const Color(0xFFFFFFFF);

  @override
  Color shadowBaseColor = const Color(0x14000000);

  @override
  Color shadowSmallColor = const Color(0x14000000);

  @override
  Color surfaceDisabledColor = const Color(0xFFDADCE0);

  @override
  Color utilityDisabledColor = const Color(0xFFAEB3BD);

  @override
  Color utilityDisabledBackgroundColor = const Color(0xFFDADCE0);

  @override
  Color utilityPositiveColor = const Color(0xFF59B68E);

  @override
  Color utilityPositiveFocusColor = const Color(0xFF278E61);

  @override
  Color utilityPositiveBackgroundColor = const Color(0xFFDDEFE7);

  @override
  Color utilityNegativeFocusColor = const Color(0xFFCE1414);

  @override
  Color utilityNegativeBackgroundColor = const Color(0xFFF6E3E6);

  @override
  Color utilityWarningColor = const Color(0xFFFAC95F);

  @override
  Color utilityWarningFocusColor = const Color(0xFFF3BB5E);

  @override
  Color utilityWarningBackgroundColor = const Color(0xFFF7EDCC);

  @override
  Color utilityInfoColor = const Color(0xFF2E82CA);

  @override
  Color utilityInfoFocusColor = const Color(0xFF0063BA);

  @override
  Color utilityInfoBackgroundColor = const Color(0xFFE4ECF6);

  @override
  double spacingNone = 0;
  @override
  double spacingXS = 4;
  @override
  double spacingS = 8;
  @override
  double spacingM = 16;
  @override
  double spacingL = 24;
  @override
  double spacingXL = 32;
  @override
  double spacingXXL = 48;

  @override
  double radiusNone = 0;
  @override
  double radiusS = 4;
  @override
  double radiusM = 8;
  @override
  double radiusL = 12;
  @override
  double radiusXL = 16;
  @override
  double radiusFull = 999;
}
