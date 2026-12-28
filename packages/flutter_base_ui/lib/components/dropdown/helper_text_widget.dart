import 'package:flutter/material.dart';
import 'package:flutter_base_core/utils/extension/size_extension.dart';
import 'package:flutter_base_ui/components/dropdown/base_dropdown_field.dart'
    show BaseDropdownField;
import 'package:flutter_base_ui/components/dropdown/base_multi_select_dropdown_field.dart'
    show BaseMultiSelectDropdownField;
import 'package:flutter_base_ui/resources/icons.dart';
import 'package:flutter_base_ui/theme/text_theme.dart';
import 'package:flutter_base_ui/utils/image_loader.dart';

/// Shared helper/error text widget used by all dropdown variants.
///
/// Extracted to avoid the same 40-line block being duplicated in
/// [BaseDropdownField] and [BaseMultiSelectDropdownField]. Any design
/// change to error/helper presentation is applied in one place.
class DropdownHelperText extends StatelessWidget {
  const DropdownHelperText({
    required this.showHelperText,
    super.key,
    this.errorText,
    this.helperText,
  });

  final bool showHelperText;
  final String? errorText;
  final String? helperText;

  @override
  Widget build(BuildContext context) {
    if (!showHelperText) return const SizedBox.shrink();

    Widget? content;
    if (errorText != null) {
      content = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          ImageLoader.fromSvg(AppIcons.dropdownError),
          SizedBox(width: 4.ws),
          Flexible(
            child: Text(
              errorText!,
              style: textContentSmall.utilityNegativeColor,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      );
    } else if (helperText != null) {
      content = Text(
        helperText!,
        style: textContentSmall.textSecondaryColor,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      );
    }

    if (content == null) return const SizedBox.shrink();

    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Padding(
        padding: EdgeInsetsDirectional.only(top: 4.hs, end: 12.ws),
        child: content,
      ),
    );
  }
}
