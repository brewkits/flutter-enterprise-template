// common_widget/form/base_dropdown_field.dart
import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_core/utils/extension/list_extension.dart';
import 'package:flutter_base_core/utils/extension/size_extension.dart';
import 'package:flutter_base_ui/components/dropdown/base_dropdown_item.dart';
import 'package:flutter_base_ui/components/dropdown/helper_text_widget.dart';
import 'package:flutter_base_ui/resources/icons.dart';
import 'package:flutter_base_ui/theme/text_theme.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';
import 'package:flutter_base_ui/utils/image_loader.dart';

/// Defines how the width of the dropdown field is calculated.
enum DropdownWidthBehavior {
  /// The field's width will match the parent's available width. (Default)
  matchParent,

  /// The field's width will adjust to fit its content (icon + text + arrow).
  wrapContent,

  /// The field's width will be set to a fixed [dropdownWidth] value.
  fixed,
}

/// A custom dropdown field styled according to the app's design system.
class BaseDropdownField<T> extends StatefulWidget {
  const BaseDropdownField({
    required this.items,
    required this.value,
    required this.onChanged,
    super.key,
    this.hintText,
    this.leadingIconPath,
    this.helperText,
    this.errorText,
    this.isDisabled = false,
    this.height = kDefaultDropdownHeight,
    this.showHelperText = false,
    this.widthBehavior = DropdownWidthBehavior.matchParent,
    this.dropdownWidth,
    this.showClearOption = false,
    this.clearOptionLabel = '...',
  }) : assert(
         widthBehavior != DropdownWidthBehavior.fixed || dropdownWidth != null,
         'dropdownWidth must be provided when widthBehavior is fixed.',
       );

  /// Default height for the dropdown field.
  static const double kDefaultDropdownHeight = 48;

  /// The list of items to display in the dropdown menu.
  final List<BaseDropdownItem<T>> items;

  /// The currently selected value.
  final T? value;

  /// Callback triggered when a new item is selected.
  final ValueChanged<T?> onChanged;

  /// Placeholder text shown when [value] is null.
  final String? hintText;

  /// An asset path (e.g., SVG) for the icon to display on the far left.
  final Widget? leadingIconPath;

  /// Text to display below the field in a normal state.
  final String? helperText;

  /// Text to display below the field in an error state.
  final String? errorText;

  /// Whether the field is interactive.
  final bool isDisabled;

  /// The height of the dropdown field. Defaults to [kDefaultDropdownHeight].
  final double height;

  /// Whether to show the helper/error text area. Defaults to false.
  final bool showHelperText;

  /// Defines how the width of the dropdown *field* is calculated. Defaults to [DropdownWidthBehavior.matchParent].
  final DropdownWidthBehavior widthBehavior;

  /// A fixed width for the dropdown field. Only used if [widthBehavior] is [DropdownWidthBehavior.fixed].
  final double? dropdownWidth;

  /// Whether to show a "Clear" option at the top of the dropdown list. Defaults to `false`.
  final bool showClearOption;

  /// The label for the "Clear" option. Defaults to "...".
  final String clearOptionLabel;

  @override
  State<BaseDropdownField<T>> createState() => _BaseDropdownFieldState<T>();
}

class _BaseDropdownFieldState<T> extends State<BaseDropdownField<T>> {
  final GlobalKey _fieldKey = GlobalKey();
  double? _renderedFieldWidth;

  BaseDropdownItem<T>? get _selectedItem {
    if (widget.value == null) return null;
    return widget.items.firstWhereOrNull((item) => item.value == widget.value);
  }

  /// Builds the interactive content of the field (icon + text + arrow).
  Widget _buildFieldContent(BuildContext context) {
    final theme = context.theme;
    final selectedItem = _selectedItem;
    final hasValue = widget.value != null;

    final Color contentColor;
    if (widget.isDisabled) {
      contentColor = theme.textDisabledTextColor;
    } else if (hasValue) {
      contentColor = theme.textPrimaryTextColor;
    } else {
      contentColor = theme.utilityPlaceHolderColor;
    }

    return Row(
      children: [
        if (widget.leadingIconPath != null) ...[
          widget.leadingIconPath!,
          SizedBox(width: 8.ws),
        ],
        Expanded(
          child: Text(
            selectedItem?.label ?? widget.hintText ?? language.searchViewText,
            style: textContentBody.copyWith(color: contentColor),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Padding(
          padding: EdgeInsetsDirectional.only(start: 8.ws), // Space from text
          child: ImageLoader.fromSvg(AppIcons.dropdown),
        ),
      ],
    );
  }

  /// Builds the special "Clear" item.
  PopupMenuItem<T?> _buildClearItem(BuildContext context) {
    return PopupMenuItem<T?>(
      child: Text(
        widget.clearOptionLabel,
        style: textContentBody.textSecondaryColor.copyWith(
          fontStyle: FontStyle.italic, // Italic (optional)
        ),
        overflow: TextOverflow.ellipsis,
        maxLines: 1,
      ),
    );
  }

  /// Builds a regular item in the dropdown list.
  PopupMenuItem<T> _buildItem(BuildContext context, BaseDropdownItem<T> item) {
    final theme = context.theme;
    final isSelected = widget.value == item.value;
    final iconPath = item.iconPath ?? widget.leadingIconPath;

    return PopupMenuItem<T>(
      value: item.value,
      child: Row(
        children: [
          if (iconPath != null) ...[iconPath, SizedBox(width: 8.ws)],
          Flexible(
            // Handle text overflow in the item
            child: Text(
              item.label,
              style: textContentBody.copyWith(
                color: isSelected
                    ? theme.primaryColor
                    : theme.textPrimaryTextColor,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ),
        ],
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
    final hasValue = widget.value != null;
    final borderRadius = BorderRadius.circular(8.rs);

    // Determine background and border colors based on state
    final Color backgroundColor;
    if (widget.isDisabled) {
      backgroundColor = theme.surfaceDisabledColor;
    } else if (isError || hasValue) {
      backgroundColor = Colors.transparent;
    } else {
      backgroundColor = Colors.transparent;
    }
    final Color borderColor;
    if (widget.isDisabled) {
      borderColor = Colors.transparent;
    } else if (isError) {
      borderColor = theme.utilityNegativeColor;
    } else {
      borderColor = theme.textOnLightColor;
    }

    // Measure width after build to constrain the menu
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final renderBox =
          _fieldKey.currentContext?.findRenderObject() as RenderBox?;
      if (renderBox != null && _renderedFieldWidth != renderBox.size.width) {
        if (mounted) {
          setState(() {
            _renderedFieldWidth = renderBox.size.width;
          });
        }
      }
    });

    // Constrain the width for the dropdown menu
    BoxConstraints? menuConstraints;
    if (_renderedFieldWidth != null) {
      menuConstraints = BoxConstraints(
        minWidth: _renderedFieldWidth!,
        maxWidth: _renderedFieldWidth!,
      );
    }

    // Build the visual part of the field
    Widget fieldVisual = Container(
      key: _fieldKey,
      // Attach key here to measure size
      height: widget.height.hs,
      padding: EdgeInsets.symmetric(horizontal: 12.ws),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: borderRadius,
        border: Border.all(color: borderColor),
      ),
      child: _buildFieldContent(context), // Inner content
    );

    // Apply width constraints or IntrinsicWidth to the visual part
    AlignmentGeometry fieldAlignment = AlignmentDirectional.centerStart; // Default for wrap/fixed
    if (widget.widthBehavior == DropdownWidthBehavior.wrapContent) {
      fieldVisual = IntrinsicWidth(child: fieldVisual); // Shrink to content
    } else if (widget.widthBehavior == DropdownWidthBehavior.fixed) {
      fieldVisual = SizedBox(width: widget.dropdownWidth, child: fieldVisual);
    } else {
      // matchParent
      // No need for SizedBox/IntrinsicWidth, it will expand in Align/Column
      fieldAlignment =
          Alignment.center; // Center when it takes up the full width
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      // Column is only as tall as its content
      crossAxisAlignment: CrossAxisAlignment.start,
      // Align helper text to the left
      children: [
        // Align to position fieldVisual for wrap/fixed
        Align(
          alignment: fieldAlignment,
          child: PopupMenuButton<T?>(
            // T? type to accept null from the clear item
            enabled: !widget.isDisabled,
            onSelected: widget.onChanged,
            offset: Offset(0, widget.height.hs + 4.hs),
            shape: RoundedRectangleBorder(borderRadius: borderRadius),
            // Rounded corners for the menu
            color: theme.backgroundPrimaryBackgroundColor,
            elevation: 4,
            constraints: menuConstraints,
            // Constrain menu width
            itemBuilder: (context) {
              // Build menu items
              final menuItems = <PopupMenuEntry<T?>>[];
              if (widget.showClearOption) {
                menuItems.add(
                  _buildClearItem(context),
                ); // Add clear item if enabled
              }
              menuItems.addAll(
                widget.items.map((item) => _buildItem(context, item)),
              ); // Add other items
              return menuItems;
            },
            // The child is the visual part (sized if necessary)
            // The ripple effect will be constrained to this child.
            child: fieldVisual,
          ),
        ),
        // Show helper/error text below
        if (widget.showHelperText) _buildHelperText(context),
      ],
    );
  }
}
