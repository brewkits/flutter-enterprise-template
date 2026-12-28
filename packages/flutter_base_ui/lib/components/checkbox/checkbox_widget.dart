import 'package:flutter/material.dart';
import 'package:flutter_base_core/utils/extension/size_extension.dart';
import 'package:flutter_base_ui/theme/text_theme.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';

/// A checkbox group widget for multiple choice selection.
///
/// Example usage:
///
/// ```dart
/// MultipleChoiceCheckboxGroup(
///   options: ['Option 1', 'Option 2', 'Option 3'],
///   defaultSelectedIndices: {0, 2},
///   onChanged: (indices) {
///     // Log.d('Selected indices: $indices');
///   },
/// )
/// ```
///
/// With error state:
///
/// ```dart
/// MultipleChoiceCheckboxGroup(
///   options: ['Option 1', 'Option 2', 'Option 3'],
///   errorIndices: {0, 2},
///   errorText: 'Please select valid options',
///   onChanged: (indices) {
///     // Log.d('Selected indices: $indices');
///   },
/// )
/// ```
///
/// With disabled options:
///
/// ```dart
/// MultipleChoiceCheckboxGroup(
///   options: ['Available', 'Sold Out', 'Coming Soon'],
///   disabledIndices: {1, 2},
///   onChanged: (indices) {
///     // Log.d('Selected indices: $indices');
///   },
/// )
/// ```
///
/// Horizontal direction:
///
/// ```dart
/// MultipleChoiceCheckboxGroup(
///   options: ['Feature 1', 'Feature 2'],
///   direction: Axis.horizontal,
///   onChanged: (indices) {
///     // Log.d('Selected: $indices');
///   },
/// )
/// ```

enum CheckboxState { defaultState, error, disabled, selected }

Color _getCheckboxColor(BuildContext context, CheckboxState state) {
  switch (state) {
    case CheckboxState.disabled:
      return context.theme.textDisabledTextColor;
    case CheckboxState.error:
      return context.theme.utilityNegativeColor;
    case CheckboxState.selected:
      return context.theme.textPrimaryTextColor;
    case CheckboxState.defaultState:
      return context.theme.textSecondaryTextColor;
  }
}

Color _getTitleColor(BuildContext context, CheckboxState state) {
  switch (state) {
    case CheckboxState.disabled:
      return context.theme.textDisabledTextColor;
    case CheckboxState.error:
      return context.theme.textSecondaryTextColor;
    case CheckboxState.selected:
      return context.theme.textPrimaryTextColor;
    case CheckboxState.defaultState:
      return context.theme.textSecondaryTextColor;
  }
}

class CustomCheckbox extends StatelessWidget {
  const CustomCheckbox({
    required this.value,
    super.key,
    this.onChanged,
    this.isError = false,
    this.isDisabled = false,
    this.width = 20.0,
    this.height = 20.0,
  });
  final bool value;
  final ValueChanged<bool?>? onChanged;
  final bool isError;
  final bool isDisabled;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    Color borderColor;
    if (isDisabled) {
      borderColor = _getCheckboxColor(context, CheckboxState.disabled);
    } else if (isError) {
      borderColor = _getCheckboxColor(context, CheckboxState.error);
    } else if (value) {
      borderColor = _getCheckboxColor(context, CheckboxState.selected);
    } else {
      borderColor = _getCheckboxColor(context, CheckboxState.defaultState);
    }

    return SizedBox(
      width: width.ws,
      height: height.ws,
      child: Transform.scale(
        scale: width.ws / Checkbox.width,
        child: Checkbox(
          value: value,
          activeColor: isError
              ? _getCheckboxColor(context, CheckboxState.error)
              : _getCheckboxColor(context, CheckboxState.selected),
          onChanged: isDisabled ? null : onChanged,
          side: BorderSide(color: borderColor, width: 2),
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
    );
  }
}

class MultipleChoiceCheckboxGroup extends StatefulWidget {
  const MultipleChoiceCheckboxGroup({
    required this.options,
    super.key,
    this.defaultSelectedIndices = const {},
    this.onChanged,
    this.direction = Axis.vertical,
    this.errorIndices = const {},
    this.disabledIndices = const {},
    this.errorText,
  });
  final List<String> options;
  final Set<int> defaultSelectedIndices;
  final ValueChanged<Set<int>>? onChanged;
  final Axis direction;
  final Set<int> errorIndices;
  final Set<int> disabledIndices;
  final String? errorText;

  @override
  State<MultipleChoiceCheckboxGroup> createState() =>
      _MultipleChoiceCheckboxGroupState();
}

class _MultipleChoiceCheckboxGroupState
    extends State<MultipleChoiceCheckboxGroup> {
  late Set<int> _selectedIndices;

  @override
  void initState() {
    super.initState();
    _selectedIndices = Set.from(widget.defaultSelectedIndices);
  }

  void _handleChanged(int index, bool? value) {
    if (widget.disabledIndices.contains(index)) return;

    setState(() {
      if (value ?? false) {
        _selectedIndices.add(index);
      } else {
        _selectedIndices.remove(index);
      }
    });
    widget.onChanged?.call(_selectedIndices);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.direction == Axis.horizontal && widget.options.length > 2) {
      return _buildHorizontalCheckboxGroup(context);
    } else {
      return _buildVerticalCheckboxGroup(context);
    }
  }

  Widget _buildVerticalCheckboxGroup(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: List.generate(widget.options.length, (index) {
        final isDisabled = widget.disabledIndices.contains(index);
        return SizedBox(
          width: double.infinity,
          child: Semantics(
            container: true,
            checked: _selectedIndices.contains(index),
            enabled: !isDisabled,
            child: InkWell(
              onTap: isDisabled
                  ? null
                  : () => _handleChanged(
                      index,
                      !_selectedIndices.contains(index),
                    ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: _generateCheckBoxRow(index),
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildCheckbox(int index) {
    return CustomCheckbox(
      value: _selectedIndices.contains(index),
      onChanged: (value) => _handleChanged(index, value),
      isError: widget.errorIndices.contains(index),
      isDisabled: widget.disabledIndices.contains(index),
      width: 16.ws,
      height: 16.hs,
    );
  }

  Text _buildTitleCheckbox(int index) {
    return Text(
      widget.options[index],
      style: textContentBody.copyWith(color: _generateTitleColor(index)),
      strutStyle: StrutStyle(
        forceStrutHeight: true, // lock line box
        height: textContentBody.height, // equals font size
        leading: 0, // no extra leading
      ),
    );
  }

  Widget _buildHorizontalCheckboxGroup(BuildContext context) {
    return Row(
      children: List.generate(widget.options.length, (index) {
        final isDisabled = widget.disabledIndices.contains(index);
        return Expanded(
          child: SizedBox(
            width: double.infinity,
            child: Semantics(
              container: true,
              checked: _selectedIndices.contains(index),
              enabled: !isDisabled,
              child: InkWell(
                onTap: isDisabled
                    ? null
                    : () => _handleChanged(
                        index,
                        !_selectedIndices.contains(index),
                      ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: _generateCheckBoxRow(index),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  List<Widget> _generateCheckBoxRow(int index) {
    return [
      // The row speaks for it: one name, one target.
      ExcludeSemantics(child: _buildCheckbox(index)),
      const SizedBox(width: 8),
      Expanded(child: _buildTitleCheckbox(index)),
    ];
  }

  Color _generateTitleColor(int index) {
    if (widget.disabledIndices.contains(index)) {
      return _getTitleColor(context, CheckboxState.disabled);
    } else if (widget.errorIndices.contains(index)) {
      return _getTitleColor(context, CheckboxState.error);
    } else if (_selectedIndices.contains(index)) {
      return _getTitleColor(context, CheckboxState.selected);
    } else {
      return _getTitleColor(context, CheckboxState.defaultState);
    }
  }
}
