import 'package:flutter/material.dart';
import 'package:flutter_base_ui/theme/app_theme_data.dart';
import 'package:flutter_base_core/utils/extension/size_extension.dart';
import 'package:flutter_base_ui/components/debounce_throttle/debounce_throttle_widgets.dart';
import 'package:flutter_base_ui/components/tab/base_chip_tab_bar.dart'
    show BaseChipTabBar;
import 'package:flutter_base_ui/theme/text_theme.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';

/// A single, styled chip widget used by [BaseChipTabBar].
/// Features Material ripple effects, focus, and long press animations with built-in throttle.
class BaseChip extends StatelessWidget {
  const BaseChip({
    required this.label,
    required this.isSelected,
    super.key,
    this.height,
    this.expandWidth = false,
    this.onTap,
    this.onLongPress,
    this.throttleDuration = const Duration(milliseconds: 500),
  });

  /// The text label to display inside the chip.
  final String label;

  /// Whether the chip is currently selected.
  final bool isSelected;

  /// An optional fixed height for the chip.
  /// If provided, the chip will be pill-shaped.
  final double? height;

  /// Whether the chip should expand to fill available width.
  /// Used in fixed tab bar mode.
  final bool expandWidth;

  /// Callback when the chip is tapped.
  final VoidCallback? onTap;

  /// Callback when the chip is long pressed.
  final VoidCallback? onLongPress;

  /// Duration for throttle to prevent spam taps.
  /// Defaults to 500ms.
  final Duration throttleDuration;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;

    // --- Style based on selection ---
    final backgroundColor = isSelected
        ? theme.textPrimaryTextColor
        : theme.backgroundPrimaryBackgroundColor;

    final textColor = isSelected
        ? AppThemeData.readableOn(backgroundColor)
        : theme.textPrimaryTextColor;

    // Use the standard text style for buttons/tabs
    final labelStyle = textContentTextInButton.copyWith(
      color: textColor,
    );

    // --- Sizing and Shape ---
    final borderRadius = (height != null)
        ? BorderRadius.circular(height! / 2)
        : BorderRadius.circular(24.rs); // Default radius

    var verticalPadding = 8.hs; // Default vertical padding if height is null
    if (height != null) {
      // Calculate approximate text height based on font size and line height
      final approxTextHeight =
          (labelStyle.fontSize ?? 16.ts) * (labelStyle.height ?? 1.25);
      // Calculate padding needed to center the text within the fixed height
      verticalPadding = (height! - approxTextHeight) / 2;
      // Ensure padding is not negative if text is taller than height
      if (verticalPadding < 0) verticalPadding = 0;
    }

    final EdgeInsetsGeometry padding = EdgeInsets.symmetric(
      horizontal: 16.ws, // Horizontal padding
      vertical: verticalPadding, // Use calculated or default vertical padding
    );

    final boxShadow = <BoxShadow>[
      BoxShadow(
        color: Colors.black.withAlpha((0.08 * 255).round()),
        blurRadius: 2,
        offset: const Offset(0, 1),
      ),
    ];

    final Widget textWidget = Text(
      label,
      style: labelStyle,
      textAlign: TextAlign.center,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );

    // Wrap with Material and ThrottledInkWell for ripple effects with throttle
    return Container(
      height: height,
      width: expandWidth ? double.infinity : null,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: boxShadow,
      ),
      child: Material(
        color: backgroundColor,
        borderRadius: borderRadius,
        child: Semantics(
          button: true,
          selected: isSelected,
          child: ThrottledButton(
            onTap: onTap,
            onLongPress: onLongPress,
            duration: throttleDuration,
            borderRadius: borderRadius,
            // Ripple color adapts to chip state
            splashColor: isSelected
                ? Colors.white.withValues(alpha: 0.2)
                : theme.primaryColor.withValues(alpha: 0.1),
            highlightColor: isSelected
                ? Colors.white.withValues(alpha: 0.1)
                : theme.primaryColor.withValues(alpha: 0.05),
            child: Container(
              padding: padding,
              alignment: Alignment.center,
              child: textWidget,
            ),
          ),
        ),
      ),
    );
  }
}
