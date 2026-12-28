import 'package:flutter/material.dart';
import 'package:flutter_base_ui/theme/text_theme.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';

/// A radio button group widget for single choice selection.
///
/// Example usage:
///
/// ```dart
/// SingleChoiceRadioGroup(
///   options: ['Male', 'Female', 'Other'],
///   defaultSelectedIndex: 0,
///   onChanged: (index) {
///     print('Selected index: $index');
///   },
/// )
/// ```
///
/// With error state:
///
/// ```dart
/// SingleChoiceRadioGroup(
///   options: ['Option 1', 'Option 2', 'Option 3'],
///   errorIndices: {0, 2},
///   errorText: 'Please select a valid option',
///   onChanged: (index) {
///     print('Selected index: $index');
///   },
/// )
/// ```
///
/// With disabled options:
///
/// ```dart
/// SingleChoiceRadioGroup(
///   options: ['Available', 'Sold Out', 'Coming Soon'],
///   disabledIndices: {1, 2},
///   onChanged: (index) {
///     print('Selected index: $index');
///   },
/// )
/// ```
///
/// Horizontal direction:
///
/// ```dart
/// SingleChoiceRadioGroup(
///   options: ['Yes', 'No'],
///   direction: Axis.horizontal,
///   onChanged: (index) {
///     print('Selected: $index');
///   },
/// )
/// ```

enum RadioState { defaultState, error, disabled, selected }

class SingleChoiceRadioGroup extends StatefulWidget {
  const SingleChoiceRadioGroup({
    required this.options,
    super.key,
    this.defaultSelectedIndex,
    this.onChanged,
    this.direction = Axis.vertical,
    this.errorIndices = const {},
    this.disabledIndices = const {},
    this.errorText,
  });
  final List<String> options;
  final int? defaultSelectedIndex;
  final ValueChanged<int?>? onChanged;
  final Axis direction;
  final Set<int> errorIndices;
  final Set<int> disabledIndices;
  final String? errorText;

  @override
  State<SingleChoiceRadioGroup> createState() => _SingleChoiceRadioGroupState();
}

class _SingleChoiceRadioGroupState extends State<SingleChoiceRadioGroup> {
  int? _selectedIndex;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.defaultSelectedIndex;
  }

  void _handleChanged(int? index) {
    if (index != null && widget.disabledIndices.contains(index)) return;

    setState(() {
      _selectedIndex = index;
    });
    widget.onChanged?.call(index);
  }

  Color _getRadioColor(RadioState state) {
    switch (state) {
      case RadioState.disabled:
        return context.theme.textDisabledTextColor;
      case RadioState.error:
        return context.theme.utilityNegativeColor;
      case RadioState.selected:
        return context.theme.textPrimaryTextColor;
      case RadioState.defaultState:
        return context.theme.textSecondaryTextColor;
    }
  }

  Color _getTitleColor(RadioState state) {
    switch (state) {
      case RadioState.disabled:
        return context.theme.textDisabledTextColor;
      case RadioState.error:
        return context.theme.textSecondaryTextColor;
      case RadioState.selected:
        return context.theme.textPrimaryTextColor;
      case RadioState.defaultState:
        return context.theme.textSecondaryTextColor;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.direction == Axis.horizontal && widget.options.length > 2) {
      return _buildHorizontalRadioGroup(context);
    } else {
      return _buildVerticalRadioGroup(context);
    }
  }

  RadioGroup<int> _buildVerticalRadioGroup(BuildContext context) {
    return RadioGroup(
      groupValue: _selectedIndex,
      onChanged: _handleChanged,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: List.generate(widget.options.length, (index) {
          final isDisabled = widget.disabledIndices.contains(index);
          return SizedBox(
            width: double.infinity,
            child: Semantics(
              container: true,
              inMutuallyExclusiveGroup: true,
              checked: _selectedIndex == index,
              enabled: !isDisabled,
              child: InkWell(
                onTap: isDisabled ? null : () => _handleChanged(index),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: _buildRadioButtonRow(index),
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  List<Widget> _buildRadioButtonRow(int index) {
    return [
      SizedBox(
        width: 13,
        height: 13,
        child: Transform.scale(
          scale: 13 / 20, //20 is the default size of Radio widget
          // The row speaks for it: one name, one target.
          child: ExcludeSemantics(child: _buildRadioButton(index)),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(child: _buildTitleRadioButton(index)),
    ];
  }

  Widget _buildRadioButton(int index) {
    return Radio<int>(
      activeColor: _getRadioColor(RadioState.selected),
      value: index,
      fillColor: WidgetStateProperty.resolveWith((states) {
        if (widget.disabledIndices.contains(index)) {
          return _getRadioColor(RadioState.disabled);
        } else if (widget.errorIndices.contains(index)) {
          return _getRadioColor(RadioState.error);
        } else if (_selectedIndex == index) {
          return _getRadioColor(RadioState.selected);
        } else {
          return _getRadioColor(RadioState.defaultState);
        }
      }),
    );
  }

  Text _buildTitleRadioButton(int index) {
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

  RadioGroup<int> _buildHorizontalRadioGroup(BuildContext context) {
    return RadioGroup<int>(
      groupValue: _selectedIndex,
      onChanged: _handleChanged,
      child: Row(
        children: List.generate(widget.options.length, (index) {
          final isDisabled = widget.disabledIndices.contains(index);
          return Expanded(
            child: SizedBox(
              width: double.infinity,
              child: Semantics(
                container: true,
                inMutuallyExclusiveGroup: true,
                checked: _selectedIndex == index,
                enabled: !isDisabled,
                child: InkWell(
                  onTap: isDisabled ? null : () => _handleChanged(index),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: _buildRadioButtonRow(index),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Color? _generateTitleColor(int index) {
    if (widget.disabledIndices.contains(index)) {
      return _getTitleColor(RadioState.disabled);
    } else if (widget.errorIndices.contains(index)) {
      return _getTitleColor(RadioState.error);
    } else if (_selectedIndex == index) {
      return _getTitleColor(RadioState.selected);
    } else {
      return _getTitleColor(RadioState.defaultState);
    }
  }
}
