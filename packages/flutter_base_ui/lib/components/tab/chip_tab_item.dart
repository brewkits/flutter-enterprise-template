import 'package:flutter_base_ui/components/tab/base_chip_tab_bar.dart'
    show BaseChipTabBar;

/// A data model for a single tab in the [BaseChipTabBar].
class ChipTabItem<T> {
  const ChipTabItem({required this.label, this.data});

  /// The text to display in the chip.
  final String label;
  final T? data;
}
