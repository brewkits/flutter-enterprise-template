// common_widget/button/base_button.dart

import 'package:flutter/material.dart';
import 'package:flutter_base_ui/components/debounce_throttle/debounce_throttle_widgets.dart';
import 'package:flutter_base_ui/theme/app_theme_data.dart';
import 'package:flutter_base_ui/theme/text_theme.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';
import 'package:flutter_base_ui/utils/image_loader.dart';

/// Defines how the button should determine its width when a specific [width]
/// is not provided.
enum ButtonWidthBehavior {
  /// The button stretches to fill the available horizontal space.
  /// **This is the default behavior.**
  full,

  /// The button shrinks to fit its content, but will not be narrower
  /// than [_defaultMinWidth].
  minWidth,

  /// The button shrinks to fit its content exactly, ignoring [_defaultMinWidth].
  content,
}

/// Defines the semantic appearance and purpose of a [BaseButton].
enum AppButtonStyle {
  /// The default, high-emphasis style (blue background, white text).
  primary,

  /// A lower-emphasis style (light grey background, dark text).
  secondary,

  /// A style used for dangerous or destructive actions (red background, white text).
  destructive,

  /// A style with a transparent background and a colored text (blue text).
  /// Used for low-emphasis actions.
  ghost,

  /// A style with a transparent background and a colored border (blue border/text).
  outline,
}

/// A custom, theme-aware button component based on [ElevatedButton].
class BaseButton extends StatelessWidget {
  /// Creates a standard button with text and an *optional* icon.
  ///
  /// Use either [icon] (IconData) OR [iconPath] (String path to SVG), not both.
  ///
  /// Throttle is enabled by default to prevent spam taps.
  /// Set [enableThrottle] to false if you need to disable it.
  const BaseButton({
    required this.text,
    super.key,
    this.icon,
    this.iconPath,
    this.onPressed,
    this.buttonStyle = AppButtonStyle.primary,
    this.isDisabled = false,
    this.isLoading = false,
    this.width,
    this.height = kDefaultButtonHeight,
    this.widthBehavior = ButtonWidthBehavior.full,
    this.isIconOnly = false,
    this.enableThrottle = true,
    this.throttleDuration = const Duration(milliseconds: 500),
    this.iconSize = const Size(_defaultIconSize, _defaultIconSize),
    this.semanticLabel,
  }) : assert(
         icon == null || iconPath == null,
         'Cannot provide both icon and iconPath. Use one or the other.',
       );

  /// Factory for creating an icon-only, circular button.
  ///
  /// Requires either [icon] (IconData) OR [iconPath] (String path to SVG).
  ///
  /// **Always pass [semanticLabel]** — an icon with no visible text has no
  /// accessible name for a screen reader unless one is supplied explicitly
  /// (e.g. `semanticLabel: 'Back'`, `semanticLabel: 'Delete'`).
  ///
  /// Throttle is enabled by default to prevent spam taps.
  /// Set [enableThrottle] to false if you need to disable it.
  factory BaseButton.iconOnly({
    Key? key,
    IconData? icon,
    String? iconPath,
    VoidCallback? onPressed,
    AppButtonStyle buttonStyle = AppButtonStyle.primary,
    bool isDisabled = false,
    bool isLoading = false,
    double size = kDefaultButtonHeight,
    Size iconSize = const Size(_defaultIconSize, _defaultIconSize),
    bool enableThrottle = true,
    Duration throttleDuration = const Duration(milliseconds: 500),
    String? semanticLabel,
  }) {
    assert(
      (icon != null && iconPath == null) || (icon == null && iconPath != null),
      'Must provide either icon or iconPath, but not both.',
    );

    return BaseButton(
      key: key,
      text: '',
      isIconOnly: true,
      icon: icon,
      iconPath: iconPath,
      onPressed: onPressed,
      buttonStyle: buttonStyle,
      isDisabled: isDisabled,
      isLoading: isLoading,
      height: size,
      width: size,
      iconSize: iconSize,
      enableThrottle: enableThrottle,
      throttleDuration: throttleDuration,
      semanticLabel: semanticLabel,
    );
  }
  // --- Default Sizing ---
  /// Default height for the button. Made public for use by convenience widgets.
  static const double kDefaultButtonHeight = 48;

  /// Default minimum width for the button when using [ButtonWidthBehavior.minWidth].
  static const double _defaultMinWidth = 160;

  /// Default border radius for the button.
  static const double _defaultBorderRadius = 12;

  // --- Icon and Loading Sizing ---
  /// Default icon size inside the button.
  static const double _defaultIconSize = 16;

  /// Spacing between icon and text in the button.
  static const double _iconSpacing = 8;

  /// Size (width and height) of the loading indicator.
  static const double _loadingIndicatorSize = 24;

  /// Stroke width of the loading indicator.
  static const double _loadingIndicatorStrokeWidth = 2.5;

  // --- Core Properties ---
  /// The text displayed on the button.
  final String text;

  /// An optional Material icon to display before the text.
  /// Use either [icon] OR [iconPath], not both.
  /// If null, only the text will be displayed (unless [iconPath] is provided).
  final IconData? icon;

  /// An optional SVG icon path to display before the text.
  /// Use either [icon] OR [iconPath], not both.
  /// If null, only the text will be displayed (unless [icon] is provided).
  final String? iconPath;

  /// The callback function that is triggered when the button is pressed.
  /// If null or if [isDisabled] or [isLoading] is true, the button will be disabled.
  final VoidCallback? onPressed;

  // --- Styling Properties ---
  /// The semantic style of the button (e.g., primary, secondary).
  /// Defaults to [AppButtonStyle.primary].
  final AppButtonStyle buttonStyle;

  /// The specific width of the button.
  /// If provided, this value takes precedence over [widthBehavior].
  final double? width;

  /// The height of the button.
  final double height;

  /// Defines the width behavior when [width] is null.
  /// Defaults to [ButtonWidthBehavior.full].
  final ButtonWidthBehavior widthBehavior;

  // --- State Properties ---
  /// Whether the button is explicitly disabled.
  final bool isDisabled;

  /// If true, displays a [CircularProgressIndicator] instead of the label
  /// and disables the button.
  final bool isLoading;

  /// If true, the button will be circular and only display the icon.
  /// This is handled automatically by the [BaseButton.iconOnly] factory.
  final bool isIconOnly;

  // --- Throttle Properties ---
  /// If true, enables throttle to prevent spam taps.
  /// Only allows one tap per [throttleDuration].
  /// Defaults to true (enabled by default to prevent spam).
  ///
  /// **Disable for:** Navigation buttons, dialogs, toggles.
  final bool enableThrottle;

  /// Duration for throttle window when [enableThrottle] is true.
  /// Defaults to 500ms.
  final Duration throttleDuration;

  /// Size of the icon when using icon-only button.
  final Size iconSize;

  /// Accessible name announced by screen readers. Only meaningful when
  /// [isIconOnly] is true — an icon with no visible text has no accessible
  /// name otherwise. Ignored when [isIconOnly] is false, since [text] already
  /// provides one.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    // If throttle is enabled, wrap with ThrottledWrapper
    if (enableThrottle && onPressed != null) {
      return ThrottledWidget(
        onPressed: onPressed,
        duration: throttleDuration,
        builder: _buildButton,
      );
    }

    // No throttle, build button directly
    return _buildButton(context, onPressed);
  }

  /// Internal method to build the actual button widget
  Widget _buildButton(BuildContext context, VoidCallback? effectiveOnPressed) {
    // 1. Resolve the active theme via context.theme, which correctly returns
    //    LightTheme or DarkTheme depending on the current ThemeCubit state.
    //    This replaces the previous extension<LightTheme>() call that returned
    //    null whenever dark mode was active.
    final theme = context.theme;

    // 2. Style Resolution
    final themeStyle = Theme.of(context).elevatedButtonTheme.style;
    final specificStyle = _getSpecificStyle(
      context,
      buttonStyle,
      theme, // AppThemeData — works for both light and dark
      isIconOnly,
      icon != null || iconPath != null,
    );

    final disabledStyle = ElevatedButton.styleFrom(
      disabledBackgroundColor: theme.backgroundDisabledBackgroundColor,
      disabledForegroundColor: theme.textDisabledTextColor,
    );

    final finalStyle =
        themeStyle?.merge(specificStyle).merge(disabledStyle) ??
        specificStyle.merge(disabledStyle);

    // 3. State Calculation
    final trulyDisabled = isDisabled || isLoading;
    final foregroundColor = _getForegroundColor(
      context,
      buttonStyle,
      theme, // AppThemeData — works for both light and dark
    );

    // 4. Build Widget
    final hasIcon = icon != null || iconPath != null;

    final label = isIconOnly
        ? _buildIcon(foregroundColor)
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (hasIcon) ...[
                _buildIcon(foregroundColor),
                const SizedBox(width: _iconSpacing),
              ],
              Flexible(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          );

    Widget coreButton = ElevatedButton(
      onPressed: trulyDisabled ? null : effectiveOnPressed,
      style: finalStyle,
      // When loading, an invisible ghost label keeps the button at its natural
      // content width while the spinner renders centered on top.  Without this,
      // ButtonWidthBehavior.content collapses to the spinner's 24 px width.
      child: isLoading
          ? Stack(
              alignment: Alignment.center,
              children: [
                Opacity(opacity: 0, child: label),
                SizedBox(
                  width: _loadingIndicatorSize,
                  height: _loadingIndicatorSize,
                  child: CircularProgressIndicator(
                    strokeWidth: _loadingIndicatorStrokeWidth,
                    color: foregroundColor,
                  ),
                ),
              ],
            )
          : label,
    );

    // An icon with no visible text has no accessible name for a screen
    // reader unless one is supplied explicitly. excludeSemantics keeps the
    // icon's own (usually absent) semantics from producing a second,
    // unlabeled node alongside this one.
    if (isIconOnly && semanticLabel != null) {
      coreButton = Semantics(
        button: true,
        label: semanticLabel,
        enabled: !trulyDisabled,
        // Excluding the button's semantics takes its tap action away too.
        onTap: trulyDisabled ? null : effectiveOnPressed,
        excludeSemantics: true,
        child: coreButton,
      );
    }

    // --- SIZING LOGIC ---
    if (width != null) {
      return SizedBox(width: width, height: height, child: coreButton);
    }

    switch (widthBehavior) {
      case ButtonWidthBehavior.full:
        return SizedBox(
          width: double.infinity,
          height: height,
          child: coreButton,
        );
      case ButtonWidthBehavior.minWidth:
        return SizedBox(
          height: height,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: _defaultMinWidth,
              minHeight: height,
            ),
            child: coreButton,
          ),
        );
      case ButtonWidthBehavior.content:
        return SizedBox(height: height, child: coreButton);
    }
  }

  /// Helper method to build the icon widget based on icon or iconPath.
  /// Priority: iconPath (SVG) > icon (IconData)
  Widget _buildIcon(Color color) {
    if (iconPath != null) {
      // SVG Icon (priority)
      return ImageLoader.fromSvg(
        iconPath!,
        width: iconSize.width,
        height: iconSize.height,
        color: color,
      );
    } else if (icon != null) {
      // Material Icon (fallback)
      return Icon(icon, size: iconSize.width, color: color);
    } else {
      // Fallback (should not happen due to usage context)
      return const SizedBox.shrink();
    }
  }

  /// Helper method to get the correct *enabled* foreground (text/icon) color.
  Color _getForegroundColor(
    BuildContext context,
    AppButtonStyle style,
    AppThemeData theme,
  ) {
    switch (style) {
      case AppButtonStyle.primary:
        return theme.onPrimaryColor;
      case AppButtonStyle.destructive:
        return AppThemeData.readableOn(theme.severityNegativeColor);
      case AppButtonStyle.secondary:
        return theme.textPrimaryTextColor;
      case AppButtonStyle.ghost:
      case AppButtonStyle.outline:
        return theme.primaryColor;
    }
  }

  /// Helper method to create a [ButtonStyle] for a specific [AppButtonStyle].
  ButtonStyle _getSpecificStyle(
    BuildContext context,
    AppButtonStyle style,
    AppThemeData theme,
    bool isIconOnly,
    bool hasIcon,
  ) {
    final fgColor = _getForegroundColor(context, style, theme);
    Color bgColor;
    var borderSide = BorderSide.none;

    switch (style) {
      case AppButtonStyle.primary:
        bgColor = theme.primaryColor;
      case AppButtonStyle.secondary:
        bgColor = theme.buttonSecondaryColor;
      case AppButtonStyle.destructive:
        bgColor = theme.severityNegativeColor;
      case AppButtonStyle.ghost:
        bgColor = Colors.transparent;
        borderSide = BorderSide.none;
      case AppButtonStyle.outline:
        bgColor = Colors.transparent;
        borderSide = BorderSide(color: fgColor);
    }

    // Adjust padding based on whether an icon is present
    final padding = isIconOnly
        ? EdgeInsets
              .zero // Icon-only button has no padding
        : !hasIcon
        ? const EdgeInsets.symmetric(horizontal: 20) // Text-only
        : const EdgeInsets.symmetric(horizontal: 16); // Icon + Text

    return ElevatedButton.styleFrom(
      backgroundColor: bgColor,
      foregroundColor: fgColor,
      textStyle: textContentTextInButton.copyWith(fontWeight: FontWeight.w600),
      elevation: 0,
      iconColor: fgColor,
      padding: padding,
      // Use the new dynamic padding
      shape: isIconOnly
          ? const CircleBorder()
          : RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(_defaultBorderRadius),
              side: borderSide,
            ),
    );
  }
}
