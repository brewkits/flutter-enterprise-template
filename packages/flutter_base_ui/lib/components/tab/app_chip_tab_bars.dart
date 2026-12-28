import 'package:flutter/material.dart';

import 'package:flutter_base_ui/components/tab/base_chip_tab_bar.dart';
import 'package:flutter_base_ui/components/tab/chip_tab_item.dart';

/// A convenience widget for a [BaseChipTabBar] with [ChipTabBarType.fixed].
///
/// This creates a tab bar where items have equal width and fill the parent space.
/// Defaults to a height of [BaseChipTabBar.kDefaultChipTabBarHeight] (48.0).
class FixedChipTabBar<T> extends StatelessWidget {
  const FixedChipTabBar({
    required this.items,
    required this.selectedIndex,
    required this.onTap,
    super.key,
    this.height = BaseChipTabBar.kDefaultChipTabBarHeight,
  });
  final List<ChipTabItem<T?>> items;
  final int? selectedIndex;
  final void Function(int index, T? data) onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    return BaseChipTabBar(
      items: items,
      selectedIndex: selectedIndex,
      onTap: onTap,
      height: height,
      tabBarType: ChipTabBarType.fixed, // Type is locked
    );
  }
}

/// A convenience widget for a [BaseChipTabBar] with [ChipTabBarType.scrollable].
///
/// This creates a tab bar where items size to their content and can scroll
/// horizontally.
/// Defaults to a height of [BaseChipTabBar.kDefaultChipTabBarHeight] (48.0).
class ScrollableChipTabBar<T> extends StatelessWidget {
  const ScrollableChipTabBar({
    required this.items,
    required this.selectedIndex,
    required this.onTap,
    super.key,
    this.height = BaseChipTabBar.kDefaultChipTabBarHeight,
  });
  final List<ChipTabItem<T?>> items;
  final int? selectedIndex;
  final void Function(int index, T? data) onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    return BaseChipTabBar<T>(
      items: items,
      selectedIndex: selectedIndex,
      onTap: onTap,
      height: height,
    );
  }
}
