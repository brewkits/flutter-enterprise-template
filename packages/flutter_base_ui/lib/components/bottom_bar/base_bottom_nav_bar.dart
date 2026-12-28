// common_widget/bottom_bar/base_bottom_nav_bar.dart

import 'package:flutter/material.dart';
import 'package:flutter_base_core/utils/extension/size_extension.dart';
import 'package:flutter_base_ui/components/bottom_bar/badge_icon.dart';
import 'package:flutter_base_ui/components/bottom_bar/bottom_nav_item.dart';
import 'package:flutter_base_ui/theme/text_theme.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';

/// A custom Bottom Navigation Bar widget that follows the design specifications.
///
/// This widget provides a fully custom implementation instead of using Flutter's
/// standard [BottomNavigationBar] to achieve specific design requirements:
///
/// **Design Features:**
/// - Thin, semi-transparent top border divider (0.5px with 30% opacity)
/// - Larger icons (32px) and appropriately sized labels (12px)
/// - Rounded rectangle ripple effect on tap (not the default circular ripple)
/// - Custom spacing and padding to match the design mockup
/// - Support for badge indicators on icons
///
/// **Usage:**
/// ```dart
/// BaseBottomNavBar(
///   items: [
///     BottomNavItem(
///       label: 'Messages',
///       selectedIconPath: 'assets/icons/message_selected.svg',
///       unselectedIconPath: 'assets/icons/message_unselected.svg',
///       badgeCount: 3,
///     ),
///   ],
///   currentIndex: 0,
///   onTap: (index) => setState(() => _currentIndex = index),
/// )
/// ```
///
/// The widget adapts to the current theme through [context.theme] extension.
class BaseBottomNavBar extends StatelessWidget {
  /// Creates a custom bottom navigation bar.
  const BaseBottomNavBar({
    required this.items,
    required this.currentIndex,
    required this.onTap,
    super.key,
    this.activeColor,
    this.inactiveColor,
    this.isVisible = true,
  });

  /// Font size for navigation labels
  static const double _fontSize = 16;

  /// Icon size for navigation items
  static const double _iconSize = 32;

  /// The list of [BottomNavItem] to display as navigation tabs.
  /// Each item contains label, icon paths, and optional badge count.
  final List<BottomNavItem> items;

  /// The index of the currently selected tab (0-based).
  final int currentIndex;

  /// Callback function triggered when a tab is tapped.
  /// Provides the index of the tapped tab.
  final ValueChanged<int> onTap;

  /// The color to use for the selected tab's icon and label.
  /// If null, defaults to [buttonPrimaryColor] from theme.
  final Color? activeColor;

  /// The color to use for unselected tabs' icons and labels.
  /// If null, defaults to [textTertiaryColor] from theme.
  final Color? inactiveColor;

  /// Controls the visibility of the entire navigation bar.
  /// If false, returns an empty [SizedBox.shrink()].
  /// Defaults to true (visible).
  final bool isVisible;

  @override
  Widget build(BuildContext context) {
    if (!isVisible) {
      return const SizedBox.shrink();
    }

    final finalActiveColor = activeColor ?? context.theme.buttonPrimaryColor;
    final finalInactiveColor = inactiveColor ?? context.theme.textTertiaryColor;

    return Container(
      decoration: BoxDecoration(
        color: context.theme.backgroundPrimaryBackgroundColor,
        border: Border(
          top: BorderSide(
            color: context.theme.utilityUiBorderColor.withValues(alpha: 0.3),
            width: 1.ws,
          ),
        ),
      ),
      child: SafeArea(
        child: ConstrainedBox(
          // Room for the 32px icons, labels and padding; grows with the
          // user's text size.
          constraints: const BoxConstraints(minHeight: 70),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: List.generate(items.length, (index) {
                final item = items[index];
                final isSelected = currentIndex == index;

                return Expanded(
                  child: _NavBarItem(
                    item: item,
                    isSelected: isSelected,
                    activeColor: finalActiveColor,
                    inactiveColor: finalInactiveColor,
                    onTap: () => onTap(index),
                    fontSize: _fontSize,
                    iconSize: _iconSize,
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

/// Internal widget representing a single navigation bar item.
///
/// This widget creates the visual representation of each tab in the bottom
/// navigation bar with the following features:
/// - Rounded rectangle ripple effect (8px border radius)
/// - Icon with optional badge indicator
/// - Text label below the icon
/// - Different styles for selected/unselected states
///
/// This is a private widget and should only be used within [BaseBottomNavBar].
class _NavBarItem extends StatelessWidget {
  const _NavBarItem({
    required this.item,
    required this.isSelected,
    required this.activeColor,
    required this.inactiveColor,
    required this.onTap,
    required this.fontSize,
    required this.iconSize,
  });

  /// The navigation item data (label, icons, badge count)
  final BottomNavItem item;

  /// Whether this item is currently selected
  final bool isSelected;

  /// Color for the selected state
  final Color activeColor;

  /// Color for the unselected state
  final Color inactiveColor;

  /// Callback when item is tapped
  final VoidCallback onTap;

  /// Font size for the label text
  final double fontSize;

  /// Size for the icon
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final color = isSelected ? activeColor : inactiveColor;

    return Semantics(
      button: true,
      selected: isSelected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          customBorder: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          splashColor: activeColor.withValues(alpha: 0.1),
          highlightColor: activeColor.withValues(alpha: 0.05),
          child: Padding(
            padding: const EdgeInsets.only(
              top: 4,
              bottom: 6,
              left: 4,
              right: 4,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  height: iconSize,
                  width: iconSize,
                  child: Center(
                    child: BadgeIcon(
                      iconPath: isSelected
                          ? item.selectedIconPath
                          : item.unselectedIconPath,
                      badgeCount: item.badgeCount,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  item.label,
                  style:
                      (isSelected
                              ? textContentSmallEmphasized
                              : textContentSmall)
                          .copyWith(
                            fontSize: fontSize,
                            color: color,
                          ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
