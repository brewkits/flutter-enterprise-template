import 'package:flutter/material.dart';
import 'package:flutter_base_core/utils/constant.dart';
import 'package:flutter_base_ui/theme/app_theme_data.dart';
import 'package:flutter_base_ui/theme/text_theme.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';
import 'package:flutter_base_ui/utils/image_loader.dart';

/// A custom widget that displays an [Icon] with a small notification badge
/// positioned over its top-right corner.
///
/// This widget is theme-aware. By default, it uses the `colorScheme.error`
/// and `colorScheme.onError` from the current [ThemeData] for the badge
/// background and text colors.
class BadgeIcon extends StatelessWidget {
  const BadgeIcon({
    required this.iconPath,
    required this.badgeCount,
    super.key,
    this.badgeColor,
    this.badgeTextColor,
  });
  static const double _iconSize = 24;
  static const EdgeInsets _containerPadding = EdgeInsets.only(top: 8);
  static const double _badgeTopOffset = -10;
  static const double _badgeLeftOffset = 16;
  static const EdgeInsets _badgePadding = EdgeInsets.symmetric(horizontal: 10);
  static final BorderRadius _badgeBorderRadius = BorderRadius.circular(4);
  static const double _badgeHeightSize = 16;
  static const double _badgeWidthMinSize = 20;

  /// The asset path for the icon to display.
  final String iconPath;

  /// The notification count. The badge is hidden if this is 0.
  final int badgeCount;

  /// Overrides the default badge background color.
  /// If null, defaults to the app theme's error color.
  final Color? badgeColor;

  /// Overrides the default badge text color.
  /// If null, defaults to `Colors.white`.
  final Color? badgeTextColor;

  @override
  Widget build(BuildContext context) {
    // Determine the final colors for the badge
    final finalBadgeColor = badgeColor ?? context.theme.utilityNegativeColor;
    final finalBadgeTextColor =
        badgeTextColor ?? AppThemeData.readableOn(finalBadgeColor);

    return Padding(
      padding: _containerPadding,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ImageLoader.fromSvg(iconPath, width: _iconSize, height: _iconSize),
          // Only build the badge if the count is greater than 0
          if (badgeCount > 0)
            PositionedDirectional(
              top: _badgeTopOffset,
              start: _badgeLeftOffset,
              child: Container(
                padding: _badgePadding,
                decoration: BoxDecoration(
                  color: finalBadgeColor,
                  borderRadius: _badgeBorderRadius,
                ),
                constraints: const BoxConstraints(
                  minWidth: _badgeWidthMinSize,
                  minHeight: _badgeHeightSize,
                ),
                child: Center(
                  child: Text(
                    badgeCount > Constant.badgeCountLimit
                        ? Constant.badgeCountLimitDisplay
                        : '$badgeCount',
                    style: textContentBodyEmphasized.copyWith(
                      color: finalBadgeTextColor,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
