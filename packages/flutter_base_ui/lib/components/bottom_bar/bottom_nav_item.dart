import 'package:flutter_base_ui/components/bottom_bar/base_bottom_nav_bar.dart'
    show BaseBottomNavBar;

/// A data model class that represents a single item in the [BaseBottomNavBar].
/// This class holds the configuration for each navigation tab.
class BottomNavItem {
  /// Creates a navigation item.
  const BottomNavItem({
    required this.selectedIconPath,
    required this.unselectedIconPath,
    required this.label,
    this.badgeCount = 0, // Default to 0, meaning no badge.
  });
  // IconData with String paths ---
  /// The asset path for the *selected* icon (e.g., "assets/icons/ic_message_selected.svg").
  final String selectedIconPath;

  /// The asset path for the *unselected* icon (e.g., "assets/icons/ic_message_unselected.svg").
  final String unselectedIconPath;

  /// The [String] label displayed below the icon.
  final String label;

  /// The notification count to display in the badge.
  /// If this value is 0 or less, the badge will be hidden.
  final int badgeCount;
}
