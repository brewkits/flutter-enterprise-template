import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_core/utils/extension/size_extension.dart';
import 'package:flutter_base_ui/theme/text_theme.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';

class TwoButtonDialog extends StatelessWidget {
  const TwoButtonDialog({
    required this.title,
    required this.content,
    super.key,
    this.leftButtonText,
    this.rightButtonText,
    this.onLeftButtonPressed,
    this.onRightButtonPressed,
    this.leftButtonTextStyle,
    this.rightButtonTextStyle,
  });

  final String title;
  final String content;
  final String? leftButtonText;
  final String? rightButtonText;
  final VoidCallback? onLeftButtonPressed;
  final VoidCallback? onRightButtonPressed;
  final TextStyle? leftButtonTextStyle;
  final TextStyle? rightButtonTextStyle;

  TextStyle get _defaultLeftButtonTextStyle => textBodyRegular.primaryColor;

  TextStyle get _defaultRightButtonTextStyle => textBodyRegular.primaryColor;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: Text(title, textAlign: TextAlign.center),
      titleTextStyle: textHeadlineRegular,
      content: Text(content, textAlign: TextAlign.center),
      contentTextStyle: textFootnoteRegular,
      contentPadding: EdgeInsets.all(16.ws),
      actionsPadding: EdgeInsets.zero,
      buttonPadding: EdgeInsets.zero,
      actions: <Widget>[
        Divider(
          height: 1,
          thickness: 1,
          color: context.theme.utilityUiBorderColor,
        ),
        IntrinsicHeight(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: <Widget>[
              _buildLeftButton(context),
              VerticalDivider(
                width: 1,
                thickness: 1,
                color: context.theme.utilityUiBorderColor,
              ),
              _buildRightButton(context),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLeftButton(BuildContext context) {
    return Expanded(
      child: TextButton(
        style: TextButton.styleFrom(
          padding: EdgeInsets.symmetric(vertical: 11.hs),
          shape: const RoundedRectangleBorder(),
        ),
        onPressed: onLeftButtonPressed ?? () => Navigator.of(context).pop(),
        child: Text(
          leftButtonText ?? language.cancel,
          style: leftButtonTextStyle ?? _defaultLeftButtonTextStyle,
        ),
      ),
    );
  }

  Widget _buildRightButton(BuildContext context) {
    return Expanded(
      child: TextButton(
        style: TextButton.styleFrom(
          padding: EdgeInsets.symmetric(vertical: 11.hs),
          shape: const RoundedRectangleBorder(),
        ),
        onPressed: onRightButtonPressed,
        child: Text(
          rightButtonText ?? language.ok,
          style: rightButtonTextStyle ?? _defaultRightButtonTextStyle,
        ),
      ),
    );
  }
}
