// lib/ui/common_widget/tab/multi_select_chip_group.dart

import 'package:flutter/material.dart';
import 'package:flutter_base_core/utils/extension/size_extension.dart';
import 'package:flutter_base_ui/components/tab/base_chip.dart';
import 'package:flutter_base_ui/components/tab/chip_tab_item.dart';

class MultiSelectChipGroup<T> extends StatefulWidget {
  const MultiSelectChipGroup({
    required this.items,
    required this.selectedIndices,
    required this.onChanged,
    super.key,
    this.height = kDefaultChipHeight,
  });
  static const double kDefaultChipHeight = 48;

  final List<ChipTabItem<T>> items;

  final List<int> selectedIndices;

  final void Function(List<int> selectedIndices, List<T?> selectedItems)
  onChanged;

  final double height;

  @override
  State<MultiSelectChipGroup<T>> createState() =>
      _MultiSelectChipGroupState<T>();
}

class _MultiSelectChipGroupState<T> extends State<MultiSelectChipGroup<T>> {
  late List<int> _selectedIndices;

  @override
  void initState() {
    super.initState();
    _selectedIndices = widget.selectedIndices;
  }

  @override
  void didUpdateWidget(covariant MultiSelectChipGroup<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedIndices != oldWidget.selectedIndices) {
      _selectedIndices = widget.selectedIndices;
    }
  }

  void _onTap(int index) {
    final newSelectedIndices = List<int>.from(_selectedIndices);
    if (newSelectedIndices.contains(index)) {
      newSelectedIndices.remove(index);
    } else {
      newSelectedIndices.add(index);
    }
    setState(() {
      _selectedIndices = newSelectedIndices;
    });
    widget.onChanged(
      _selectedIndices,
      _selectedIndices.map((i) => widget.items[i].data).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: List.generate(widget.items.length, (index) {
          final item = widget.items[index];
          final isSelected = _selectedIndices.contains(index);

          return Padding(
            padding: EdgeInsetsDirectional.only(start: index == 0 ? 0 : 8.ws),
            child: BaseChip(
              label: item.label,
              isSelected: isSelected,
              height: widget.height.hs,
              onTap: () => _onTap(index),
            ),
          );
        }),
      ),
    );
  }
}
