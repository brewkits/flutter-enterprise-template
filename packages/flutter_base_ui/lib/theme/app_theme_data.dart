import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_base_core/constants/enum/app_theme.dart';
import 'package:flutter_base_ui/theme/app_theme_tokens.dart';
import 'package:flutter_base_ui/theme/dark_theme.dart';
import 'package:flutter_base_ui/theme/light_theme.dart';

export 'package:flutter_base_core/constants/enum/app_theme.dart';
export 'package:flutter_base_ui/theme/app_theme_tokens.dart'
    show AppThemeTokens;

abstract class AppThemeData extends ThemeExtension<AppThemeData>
    implements AppThemeTokens {
  abstract AppTheme theme;

  /// Every token can be replaced, so an app brands the base without editing
  /// it (`AppExtensions.theme`): `base.copyWith(primaryColor: ...)`.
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
  });

  /// The page background: a light grey under white cards in light mode, the
  /// darkest surface in dark mode.
  Color get pageBackgroundColor => theme == AppTheme.dark
      ? backgroundPrimaryBackgroundColor
      : backgroundAllGreyBackgroundColor;

  /// Cards, sheets, dialogs, app bars and inputs.
  Color get cardColor => theme == AppTheme.dark
      ? backgroundSecondaryBackgroundColor
      : backgroundPrimaryBackgroundColor;

  /// WCAG contrast ratio of two opaque colours, 1 to 21.
  static double contrast(Color a, Color b) {
    final (la, lb) = (a.computeLuminance(), b.computeLuminance());
    return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
  }

  /// A colour for text and icons on [background] that can be read there
  /// (4.5:1): [preferred] when it can, else white or black, one of which
  /// always can. An app that sets its own brand colour keeps readable buttons
  /// without setting a text colour for them.
  static Color readableOn(Color background, {Color preferred = Colors.white}) {
    if (contrast(preferred, background) >= 4.5) return preferred;
    return contrast(Colors.white, background) >= contrast(Colors.black, background)
        ? Colors.white
        : Colors.black;
  }

  /// Text and icons on [primaryColor].
  Color get onPrimaryColor => readableOn(primaryColor, preferred: textColorOnPrimaryColor);

  /// The one [ThemeData] for the app. Every Material component takes its
  /// shape, colour and type from the tokens here, so a screen built from
  /// stock widgets already matches the design system.
  ThemeData toThemeData() {
    final isDark = theme == AppTheme.dark;
    final brightness = isDark ? Brightness.dark : Brightness.light;
    final scheme = ColorScheme.fromSeed(
      seedColor: primaryColor,
      brightness: brightness,
    ).copyWith(
      primary: primaryColor,
      onPrimary: onPrimaryColor,
      surface: cardColor,
      onSurface: textPrimaryTextColor,
      onSurfaceVariant: textTertiaryColor,
      error: severityNegativeColor,
      onError: readableOn(severityNegativeColor),
      outline: utilityLayoutBorderColor,
      outlineVariant: utilityUiBorderColor,
      surfaceTint: Colors.transparent,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
    );
    TextStyle? strong(TextStyle? s, FontWeight w, {double? spacing}) =>
        s?.copyWith(fontWeight: w, letterSpacing: spacing, color: textPrimaryTextColor);
    final applied = base.textTheme.apply(
      bodyColor: textPrimaryTextColor,
      displayColor: textPrimaryTextColor,
    );
    final text = applied.copyWith(
      headlineMedium: strong(applied.headlineMedium, FontWeight.w700, spacing: -0.5),
      headlineSmall: strong(applied.headlineSmall, FontWeight.w700, spacing: -0.3),
      titleLarge: strong(applied.titleLarge, FontWeight.w600),
      titleMedium: strong(applied.titleMedium, FontWeight.w600),
      titleSmall: strong(applied.titleSmall, FontWeight.w600),
      bodySmall: applied.bodySmall?.copyWith(color: textTertiaryColor),
      labelLarge: applied.labelLarge?.copyWith(fontWeight: FontWeight.w600),
    );

    RoundedRectangleBorder rounded(double r, {BorderSide side = BorderSide.none}) =>
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(r), side: side);
    final hairline = BorderSide(color: utilityUiBorderColor);
    OutlineInputBorder inputBorder(Color color, {double width = 1}) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusL),
          borderSide: BorderSide(color: color, width: width),
        );
    const buttonSize = Size(64, 48);
    const buttonText = TextStyle(fontSize: 15, fontWeight: FontWeight.w600);

    return base.copyWith(
      primaryColor: primaryColor,
      canvasColor: cardColor,
      scaffoldBackgroundColor: pageBackgroundColor,
      cardColor: cardColor,
      dividerColor: utilityUiBorderColor,
      textTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: cardColor,
        foregroundColor: textPrimaryTextColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleSpacing: spacingM,
        titleTextStyle: text.titleLarge?.copyWith(fontSize: 18),
        shape: Border(bottom: hairline),
      ),
      cardTheme: CardThemeData(
        color: cardColor,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: rounded(radiusXL, side: hairline),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: buttonSize,
          shape: rounded(radiusL),
          textStyle: buttonText,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          minimumSize: buttonSize,
          shape: rounded(radiusL),
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: buttonSize,
          shape: rounded(radiusL),
          side: BorderSide(color: utilityLayoutBorderColor),
          foregroundColor: textPrimaryTextColor,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: rounded(radiusM),
          textStyle: buttonText,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cardColor,
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: spacingM, vertical: 14),
        hintStyle: TextStyle(color: textPlaceholder),
        prefixIconColor: textTertiaryColor,
        suffixIconColor: textTertiaryColor,
        border: inputBorder(utilityLayoutBorderColor),
        enabledBorder: inputBorder(utilityLayoutBorderColor),
        focusedBorder: inputBorder(primaryColor, width: 1.6),
        errorBorder: inputBorder(severityNegativeColor),
        focusedErrorBorder: inputBorder(severityNegativeColor, width: 1.6),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: cardColor,
        side: hairline,
        shape: rounded(radiusM, side: hairline),
        labelStyle: text.labelMedium,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        shape: rounded(20),
        titleTextStyle: text.titleLarge,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: cardColor,
        dragHandleColor: utilityLayoutBorderColor,
        constraints: const BoxConstraints(maxWidth: 560),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: rounded(radiusL),
      ),
      dividerTheme: DividerThemeData(
        color: utilityUiBorderColor,
        thickness: 1,
        space: 1,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: textTertiaryColor,
        shape: rounded(radiusL),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: primaryColor,
        unselectedLabelColor: textTertiaryColor,
        indicatorColor: primaryColor,
        dividerColor: utilityUiBorderColor,
        labelStyle: text.titleSmall,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          minimumSize: buttonSize,
          side: BorderSide(color: utilityLayoutBorderColor),
          shape: rounded(radiusL),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: textPrimaryTextColor.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(radiusM),
        ),
        textStyle: TextStyle(color: cardColor, fontSize: 12),
      ),
      extensions: [this],
    );
  }
}

extension AppThemeExtension on AppTheme {
  AppThemeData toAppThemeData() {
    switch (this) {
      case AppTheme.light:
        return LightTheme.self();
      case AppTheme.dark:
        return DarkTheme.self();
    }
  }
}
