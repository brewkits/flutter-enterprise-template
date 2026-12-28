import 'package:flutter/material.dart';
import 'package:flutter_base_ui/components/dropdown/base_dropdown_field.dart'
    show BaseDropdownField;

/// A data model for a single item in the [BaseDropdownField].
///
/// [T] is the type of the value that this item represents.
class BaseDropdownItem<T> {
  const BaseDropdownItem({
    required this.id,
    required this.label,
    required this.value,
    this.iconPath,
  });

  /// A unique identifier for the item.
  final String id;

  /// The text to display in the list and when selected.
  final String label;

  /// The unique value associated with this item.
  final T value;

  /// An optional asset path (e.g., SVG) for the icon
  /// or widget
  /// to display before the label.
  final Widget? iconPath;
}
