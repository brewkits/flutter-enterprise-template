// common_widget/dropdown/base_multi_select_dropdown_field.dart
import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_core/utils/extension/size_extension.dart';
import 'package:flutter_base_ui/components/dropdown/base_dropdown_item.dart';
import 'package:flutter_base_ui/components/dropdown/helper_text_widget.dart';
import 'package:flutter_base_ui/resources/icons.dart';
import 'package:flutter_base_ui/theme/text_theme.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';
import 'package:flutter_base_ui/utils/image_loader.dart';

/// A custom multi-select dropdown field styled according to the app's design system.
class BaseMultiSelectDropdownField<T> extends StatefulWidget {
  const BaseMultiSelectDropdownField({
    required this.items,
    required this.values,
    required this.onChanged,
    super.key,
    this.hintText,
    this.leadingIconPath,
    this.helperText,
    this.errorText,
    this.isDisabled = false,
    this.height = 48.0,
    this.showHelperText = false,
  });

  /// The list of items to display in the dropdown menu.
  final List<BaseDropdownItem<T>> items;

  /// The currently selected values.
  final List<T> values;

  /// Callback triggered when selection changes.
  final ValueChanged<List<T>> onChanged;

  /// Placeholder text shown when [values] is empty.
  final String? hintText;

  /// An asset path (e.g., SVG) for the icon to display on the far left.
  final Widget? leadingIconPath;

  /// Text to display below the field in a normal state.
  final String? helperText;

  /// Text to display below the field in an error state.
  final String? errorText;

  /// Whether the field is interactive.
  final bool isDisabled;

  /// The height of the dropdown field. Defaults to 48.
  final double height;

  /// Whether to show the helper/error text area. Defaults to false.
  final bool showHelperText;

  @override
  State<BaseMultiSelectDropdownField<T>> createState() =>
      _BaseMultiSelectDropdownFieldState<T>();
}

class _BaseMultiSelectDropdownFieldState<T>
    extends State<BaseMultiSelectDropdownField<T>> {
  final GlobalKey _fieldKey = GlobalKey();
  OverlayEntry? _overlayEntry;
  final LayerLink _layerLink = LayerLink();
  bool _isDropdownOpen = false;
  final ScrollController _scrollController = ScrollController();

  void _toggleDropdown() {
    if (widget.isDisabled) return;

    if (_overlayEntry == null) {
      _showDropdown();
    } else {
      _hideDropdown();
    }
  }

  void _showDropdown() {
    setState(() {
      _isDropdownOpen = true;
    });

    _overlayEntry = OverlayEntry(
      builder: (context) => _MultiSelectDropdownOverlay<T>(
        layerLink: _layerLink,
        fieldKey: _fieldKey,
        items: widget.items,
        selectedValues: widget.values,
        scrollController: _scrollController,
        onChanged: (newValues) {
          widget.onChanged(newValues);
          // Wait for next frame after field rebuilds, then rebuild overlay
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _overlayEntry?.markNeedsBuild();
          });
        },
        onClose: _hideDropdown,
      ),
    );

    Overlay.of(context).insert(_overlayEntry!);
  }

  void _hideDropdown() {
    _overlayEntry?.remove();
    _overlayEntry = null;
    if (mounted) {
      setState(() {
        _isDropdownOpen = false;
      });
    }
  }

  @override
  void dispose() {
    _overlayEntry?.remove();
    _overlayEntry = null;
    _scrollController.dispose();
    super.dispose();
  }

  void _removeItem(T value) {
    final newValues = List<T>.from(widget.values);
    newValues.remove(value);
    widget.onChanged(newValues);
  }

  Widget _buildFieldContent(BuildContext context) {
    final theme = context.theme;
    final hasValue = widget.values.isNotEmpty;

    if (!hasValue) {
      // Show placeholder when no items selected
      final contentColor = widget.isDisabled
          ? theme.textDisabledTextColor
          : theme.utilityPlaceHolderColor;

      return Row(
        children: [
          if (widget.leadingIconPath != null) ...[
            widget.leadingIconPath!,
            SizedBox(width: 8.ws),
          ],
          Expanded(
            child: Text(
              widget.hintText ?? language.searchViewText,
              style: textContentBody.copyWith(color: contentColor),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Container(
            width: 1.ws,
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: 8.ws),
            color: context.theme.surfaceDisabledColor,
          ),
          Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 8.ws),
              child: ImageLoader.fromSvg(AppIcons.dropdown),
            ),
          ),
        ],
      );
    }

    // Show selected items as chips
    final selectedItems = widget.values
        .map((value) {
          final item = widget.items.firstWhere(
            (item) => item.value == value,
            orElse: () => BaseDropdownItem(id: '0', value: value, label: ''),
          );
          return item;
        })
        .where((item) => item.label.isNotEmpty)
        .toList();

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.leadingIconPath != null) ...[
            Center(child: widget.leadingIconPath),
            SizedBox(width: 8.ws),
          ],
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 8.hs),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: selectedItems.asMap().entries.map((entry) {
                  final index = entry.key;
                  final item = entry.value;
                  final isLast = index == selectedItems.length - 1;
                  return Padding(
                    padding: EdgeInsets.only(bottom: isLast ? 0 : 4.hs),
                    child: _buildChip(context, item),
                  );
                }).toList(),
              ),
            ),
          ),
          Container(
            width: 1.ws,
            margin: EdgeInsets.symmetric(horizontal: 8.ws),
            color: context.theme.surfaceDisabledColor,
          ),
          Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 8.ws),
              child: ImageLoader.fromSvg(AppIcons.dropdown),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChip(BuildContext context, BaseDropdownItem<T> item) {
    final theme = context.theme;

    return GestureDetector(
      // Consume tap events to prevent propagating to barrier
      onTap: () {},
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12.ws, vertical: 8.hs),
        decoration: BoxDecoration(
          color: theme.utilityDisabledBackgroundColor,
          borderRadius: BorderRadius.circular(16.rs),
          border: Border.all(color: Colors.transparent, width: 0),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Check icon with border - tappable to remove with animation
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: widget.isDisabled
                    ? null
                    : () {
                        _removeItem(item.value);
                        // Consume event to prevent parent InkWell from toggling dropdown
                      },
                customBorder: const CircleBorder(),
                child: Container(
                  padding: EdgeInsets.all(2.ws),
                  decoration: BoxDecoration(
                    color: theme.buttonPrimaryColor.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: theme.buttonPrimaryColor.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Icon(
                    Icons.check,
                    size: 12.ws,
                    color: theme.buttonPrimaryColor,
                  ),
                ),
              ),
            ),
            SizedBox(width: 8.ws),
            // Vertical divider
            Container(
              width: 1.ws,
              height: 16.hs,
              color: theme.textTertiaryColor.withValues(alpha: 0.3),
            ),
            SizedBox(width: 8.ws),
            // Label text
            Flexible(
              child: Text(
                item.label,
                style: textContentBody.textSecondaryColor,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHelperText(BuildContext context) => DropdownHelperText(
    showHelperText: widget.showHelperText,
    errorText: widget.errorText,
    helperText: widget.helperText,
  );

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final isError = widget.errorText != null && widget.showHelperText;
    final hasValue = widget.values.isNotEmpty;
    final borderRadius = BorderRadius.circular(8.rs);

    final Color backgroundColor;
    if (widget.isDisabled) {
      backgroundColor = theme.surfaceDisabledColor;
    } else {
      backgroundColor = theme.surfaceSubBackgroundColor;
    }

    final Color borderColor;
    if (widget.isDisabled) {
      borderColor = Colors.transparent;
    } else if (isError) {
      borderColor = theme.utilityNegativeColor;
    } else if (_isDropdownOpen) {
      borderColor = theme.surfaceSubBackgroundColor;
    } else {
      borderColor = Colors.transparent;
    }

    return CompositedTransformTarget(
      link: _layerLink,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            key: _fieldKey,
            onTap: widget.isDisabled ? null : _toggleDropdown,
            borderRadius: borderRadius,
            child: Container(
              // Use auto height for chips, fixed height for placeholder
              constraints: BoxConstraints(minHeight: widget.height.hs),
              padding: EdgeInsets.symmetric(horizontal: 12.ws),
              decoration: BoxDecoration(
                color: backgroundColor,
                borderRadius: borderRadius,
                border: Border.all(color: borderColor),
              ),
              child: hasValue
                  ? _buildFieldContent(context)
                  : SizedBox(
                      height: widget.height.hs,
                      child: _buildFieldContent(context),
                    ),
            ),
          ),
          if (widget.showHelperText) _buildHelperText(context),
        ],
      ),
    );
  }
}

class _MultiSelectDropdownOverlay<T> extends StatefulWidget {
  const _MultiSelectDropdownOverlay({
    required this.layerLink,
    required this.fieldKey,
    required this.items,
    required this.selectedValues,
    required this.scrollController,
    required this.onChanged,
    required this.onClose,
  });
  final LayerLink layerLink;
  final GlobalKey fieldKey;
  final List<BaseDropdownItem<T>> items;
  final List<T> selectedValues;
  final ScrollController scrollController;
  final ValueChanged<List<T>> onChanged;
  final VoidCallback onClose;

  @override
  State<_MultiSelectDropdownOverlay<T>> createState() =>
      _MultiSelectDropdownOverlayState<T>();
}

class _MultiSelectDropdownOverlayState<T>
    extends State<_MultiSelectDropdownOverlay<T>> {
  late List<T> _localSelectedValues;

  @override
  void initState() {
    super.initState();
    _localSelectedValues = List<T>.from(widget.selectedValues);
  }

  @override
  void didUpdateWidget(_MultiSelectDropdownOverlay<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Sync from parent if values changed externally (e.g., chip removal)
    if (oldWidget.selectedValues != widget.selectedValues) {
      setState(() {
        _localSelectedValues = List<T>.from(widget.selectedValues);
      });
    }
  }

  void _toggleItem(T value) {
    setState(() {
      if (_localSelectedValues.contains(value)) {
        _localSelectedValues.remove(value);
      } else {
        _localSelectedValues.add(value);
      }
    });
    // Notify parent to update chips
    widget.onChanged(List<T>.from(_localSelectedValues));
  }

  void _handleClose() {
    // Close dropdown (selection already applied immediately)
    widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final screenHeight = MediaQuery.of(context).size.height;

    // Get actual field dimensions dynamically
    final renderBox =
        widget.fieldKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) {
      return const SizedBox.shrink();
    }

    final fieldSize = renderBox.size;
    final fieldOffset = renderBox.localToGlobal(Offset.zero);
    final availableHeight =
        screenHeight - fieldOffset.dy - fieldSize.height - 32.hs - 4.hs;

    return Stack(
      children: [
        // Barrier to close dropdown and confirm selections
        Positioned.fill(
          child: GestureDetector(
            onTap: _handleClose,
            behavior: HitTestBehavior.opaque,
            child: Container(color: Colors.transparent),
          ),
        ),
        // Dropdown menu
        CompositedTransformFollower(
          link: widget.layerLink,
          showWhenUnlinked: false,
          offset: Offset(0, fieldSize.height + 4.hs),
          child: GestureDetector(
            onTap: () {}, // Prevent tap from propagating to barrier
            child: Material(
              elevation: 8,
              shadowColor: Colors.black.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(8.rs),
              color: theme.backgroundPrimaryBackgroundColor,
              child: Container(
                width: fieldSize.width,
                constraints: BoxConstraints(maxHeight: availableHeight),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: theme.surfaceSubBackgroundColor,
                  ),
                  borderRadius: BorderRadius.circular(8.rs),
                ),
                child: ListView.builder(
                  controller: widget.scrollController,
                  shrinkWrap: true,
                  padding: EdgeInsets.only(
                    top: 16.hs,
                    bottom: 32.hs,
                  ),
                  itemCount: widget.items.length,
                  itemBuilder: (context, index) {
                    final item = widget.items[index];
                    final isSelected = _localSelectedValues.contains(
                      item.value,
                    );

                    return Container(
                      margin: EdgeInsets.symmetric(
                        horizontal: 4.ws,
                        vertical: 2.hs,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? theme.surfaceSubBackgroundColor
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(8.ws),
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => _toggleItem(item.value),
                          borderRadius: BorderRadius.circular(8.ws),
                          child: Container(
                            height: 38.hs,
                            padding: EdgeInsets.symmetric(horizontal: 20.ws),
                            alignment: AlignmentDirectional.centerStart,
                            child: Text(
                              item.label,
                              style: textContentBody.textPrimaryTextColor,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
