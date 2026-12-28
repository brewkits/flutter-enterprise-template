import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_core/utils/extension/size_extension.dart';
import 'package:flutter_base_ui/components/button/base_button.dart';
import 'package:flutter_base_ui/components/checkbox/checkbox_widget.dart';
import 'package:flutter_base_ui/resources/icons.dart';
import 'package:flutter_base_ui/theme/text_theme.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';
import 'package:flutter_base_ui/utils/image_loader.dart';

class GroupFilterItem<T> {
  GroupFilterItem({required this.items, this.label});
  final String? label;
  List<FilterItem<T>> items;
}

class FilterItem<T> {
  FilterItem({required this.label, this.data, this.isSelected = false});
  bool isSelected;
  final String label;
  final T? data;
}

class FunnelFilter<T> extends StatefulWidget {
  const FunnelFilter({
    required this.onChanged,
    required this.items,
    super.key,
    this.iconFilter,
    this.initialSelectedItems = const [],
  });
  final Widget? iconFilter;
  final void Function(List<T?> selectedItems) onChanged;
  final List<T?> initialSelectedItems;
  final List<GroupFilterItem<T?>> items;

  @override
  State<StatefulWidget> createState() => _FunnelFilterState<T>();
}

class _FunnelFilterState<T> extends State<FunnelFilter<T>> {
  int numItemSelected = 0;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.theme.buttonSecondaryColor,
      borderRadius: BorderRadius.circular(20.rs),
      clipBehavior: Clip.antiAliasWithSaveLayer,
      child: InkWell(
        onTap: _showFilterBottomSheet,
        child: Container(
          alignment: Alignment.center,
          height: 40.ws,
          padding: EdgeInsets.symmetric(horizontal: 10.ws),
          child: Row(children: [_buildIconFilter(), _buildNumItemSelected()]),
        ),
      ),
    );
  }

  Widget _buildIconFilter() {
    return widget.iconFilter ??
        ImageLoader.fromSvg(AppIcons.funnel, width: 20.ws, height: 20.ws);
  }

  Widget _buildNumItemSelected() {
    numItemSelected = widget.initialSelectedItems.length;
    return numItemSelected > 0
        ? Row(
            children: [
              SizedBox(width: 8.ws),
              Container(
                alignment: Alignment.center,
                height: 20.hs,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: ShapeDecoration(
                  color: context
                      .theme
                      .utilityNegativeColor /* color-utility-negative */,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                child: Text(
                  '$numItemSelected',
                  style: textContentSmallEmphasized.onDarkColor,
                ),
              ),
            ],
          )
        : const SizedBox();
  }

  void _showFilterBottomSheet() {
    // showFullScreenBottomSheet(context: context, child: _FilterContent<T>(
    //   items: widget.items,
    //   onChanged: widget.onChanged,
    //   initialSelectedItems: widget.initialSelectedItems,
    // ));
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) {
        return _FilterContent<T>(
          items: widget.items,
          onChanged: (itemsChanged) {
            // setState(() {
            //   numItemSelected = itemsChanged.length;
            // });
            widget.onChanged(itemsChanged);
          },
          initialSelectedItems: widget.initialSelectedItems,
        );
      },
    );
  }
}

class _FilterContent<T> extends StatefulWidget {
  const _FilterContent({
    required this.items,
    required this.onChanged,
    required this.initialSelectedItems,
    super.key,
  });
  final List<GroupFilterItem<T?>> items;
  final void Function(List<T?> selectedItems) onChanged;
  final List<T?> initialSelectedItems;

  @override
  State<_FilterContent<T>> createState() => _FilterContentState<T>();
}

class _FilterContentState<T> extends State<_FilterContent<T>> {
  late List<GroupFilterItem<T?>> _localItems;

  @override
  void initState() {
    super.initState();
    _localItems = widget.items.map((group) {
      return GroupFilterItem(
        label: group.label,
        items: group.items.map((item) {
          return FilterItem(
            label: item.label,
            data: item.data,
            isSelected: widget.initialSelectedItems.contains(item.data),
          );
        }).toList(),
      );
    }).toList();
  }

  void _onConfirm() {
    final selectedItems = _localItems
        .expand((group) => group.items)
        .where((item) => item.isSelected)
        .map((item) => item.data)
        .toList();
    widget.onChanged(selectedItems);
    Navigator.of(context).pop();
  }

  void _onReset() {
    setState(() {
      for (final group in _localItems) {
        for (final item in group.items) {
          item.isSelected = false;
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      heightFactor: 0.9,
      child: Container(
        decoration: BoxDecoration(
          color: context.theme.backgroundPrimaryBackgroundColor,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
        ),
        child: Column(
          children: [
            _buildCloseButton(),
            Expanded(child: _buildFilterList()),
            _buildActionButtons(),
          ],
        ),
      ),
    );
  }

  Widget _buildCloseButton() {
    return Align(
      alignment: AlignmentDirectional.topEnd,
      child: IconButton(
        icon: const Icon(Icons.close),
        onPressed: () => Navigator.of(context).pop(),
      ),
    );
  }

  Widget _buildFilterList() {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.ws),

      child: ListView.separated(
        itemCount: _localItems.length,
        separatorBuilder: (context, index) => const Divider(),
        itemBuilder: (context, groupIndex) {
          return _buildFilterGroup(_localItems[groupIndex]);
        },
      ),
    );
  }

  Widget _buildFilterGroup(GroupFilterItem<T?> group) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (group.label != null && group.label!.isNotEmpty)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.ws, vertical: 8.ws),
            child: Text(group.label!, style: textContentBody.secondaryColor),
          ),
        ...group.items.map(_buildFilterItem),
      ],
    );
  }

  Widget _buildFilterItem(FilterItem<T?> item) {
    return InkWell(
      onTap: () {
        setState(() {
          item.isSelected = !item.isSelected;
        });
      },
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 16.ws, vertical: 8.ws),
        child: Row(
          children: [
            CustomCheckbox(
              value: item.isSelected,
              onChanged: (value) {
                setState(() {
                  item.isSelected = value ?? false;
                });
              },
            ),
            SizedBox(width: 8.ws),
            Expanded(
              child: Text(item.label, style: textContentBody.secondaryColor),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButtons() {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 16.hs, horizontal: 16.ws),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildConfirmButton(),
            SizedBox(height: 8.ws),
            _buildResetButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildConfirmButton() {
    return BaseButton(text: language.confirm, onPressed: _onConfirm);
  }

  Widget _buildResetButton() {
    return BaseButton(
      text: language.reset,
      onPressed: _onReset,
      buttonStyle: AppButtonStyle.secondary,
    );
  }
}
