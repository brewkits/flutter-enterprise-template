// common_widget/tab/base_chip_tab_bar.dart

import 'package:flutter/material.dart';
import 'package:flutter_base_core/utils/extension/size_extension.dart';
import 'package:flutter_base_ui/components/tab/app_chip_tab_bars.dart'
    show FixedChipTabBar, ScrollableChipTabBar;
import 'package:flutter_base_ui/components/tab/base_chip.dart';
import 'package:flutter_base_ui/components/tab/chip_tab_item.dart';

/// Defines the layout behavior of the [BaseChipTabBar].
enum ChipTabBarType {
  /// All tabs are given equal width, filling the parent.
  fixed,

  /// Tabs are sized based on their content and can be
  /// scrolled horizontally if they overflow.
  scrollable,
}

/// A horizontal tab bar built from [BaseChip] widgets.
/// For convenience, use [FixedChipTabBar] or [ScrollableChipTabBar] instead.
class BaseChipTabBar<T> extends StatelessWidget {
  const BaseChipTabBar({
    required this.items,
    required this.onTap,
    super.key,
    this.selectedIndex,
    // UPDATED: Use the public constant for the default
    this.height = kDefaultChipTabBarHeight,
    // Defaults to scrollable, but convenience widgets override this
    this.tabBarType = ChipTabBarType.scrollable,
  });

  /// Default height for the tab bar. Made public for convenience widgets.
  static const double kDefaultChipTabBarHeight = 48;

  /// Extra vertical space added only for scrollable mode to prevent shadow clipping.
  static const double _scrollableShadowPadding = 4;

  /// The list of data models for the tabs to display.
  final List<ChipTabItem<T?>> items;

  /// The index of the currently selected tab.
  final int? selectedIndex;

  /// Callback function triggered when a chip is tapped.
  final void Function(int index, T? data) onTap;

  /// The desired *visual* height of the chips.
  final double height;

  /// The layout behavior of the tab bar.
  final ChipTabBarType tabBarType;

  @override
  Widget build(BuildContext context) {
    Widget content;

    switch (tabBarType) {
      case ChipTabBarType.fixed:
        final containerHeight = height + 8.hs;
        final containerRadius = containerHeight / 2;

        content = SizedBox(
          height: containerHeight,
          child: Card(
            color: Colors.transparent,
            margin: EdgeInsets.zero,
            shadowColor: Colors.black.withAlpha((0.05 * 255).round()),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(containerRadius),
              side: BorderSide(
                color: Colors.black.withAlpha((0.05 * 255).round()),
                width: 2,
              ),
            ),
            child: Padding(
              padding: EdgeInsets.all(4.rs),
              child: Row(
                children: List.generate(items.length, (index) {
                  final item = items[index];
                  final isSelected = (index == selectedIndex);

                  return Expanded(
                    child: Padding(
                      padding: EdgeInsetsDirectional.only(
                        start: index == 0 ? 0 : 8.ws,
                      ),
                      child: BaseChip(
                        label: item.label,
                        isSelected: isSelected,
                        expandWidth: true,
                        height: height,
                        onTap: () => onTap(index, item.data),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        );

      case ChipTabBarType.scrollable:
        content = SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none, // Allow shadow
          child: Row(
            children: List.generate(items.length, (index) {
              final item = items[index];
              final isSelected = (index == selectedIndex);

              return Padding(
                padding: EdgeInsetsDirectional.only(
                  start: index == 0 ? 0 : 8.ws,
                ),
                child: BaseChip(
                  label: item.label,
                  isSelected: isSelected,
                  height: height,
                  onTap: () => onTap(index, item.data),
                ),
              );
            }),
          ),
        );
    }

    // Adjust container height for scrollable shadow
    // For fixed mode, height is already set in the Container itself
    final finalContainerHeight = (tabBarType == ChipTabBarType.scrollable)
        ? height + _scrollableShadowPadding.hs
        : height + 8.hs;

    return SizedBox(height: finalContainerHeight, child: content);
  }
}
