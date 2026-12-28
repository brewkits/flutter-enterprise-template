import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_core/utils/extension/size_extension.dart';
import 'package:flutter_base_ui/resources/icons.dart';
import 'package:flutter_base_ui/theme/text_theme.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';
import 'package:flutter_base_ui/utils/image_loader.dart';

class ErrorDialog extends StatelessWidget {
  const ErrorDialog({
    required this.content,
    super.key,
    this.buttonText,
    this.onButtonPressed,
    this.buttonTextStyle,
  });

  final String content;
  final String? buttonText;
  final VoidCallback? onButtonPressed;
  final TextStyle? buttonTextStyle;

  TextStyle get _defaultButtonTextStyle => textBodyRegular.primaryColor;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: ImageLoader.fromSvg(
        AppIcons.circleExclamation,
        color: context.theme.severityNegativeColor,
        width: 48.ws,
        height: 48.hs,
      ),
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
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: <Widget>[_buildButton(context)],
        ),
      ],
    );
  }

  Widget _buildButton(BuildContext context) {
    return Expanded(
      child: TextButton(
        style: TextButton.styleFrom(
          padding: EdgeInsets.symmetric(vertical: 11.hs),
          shape: const RoundedRectangleBorder(),
        ),
        onPressed: onButtonPressed ?? () => Navigator.of(context).pop(),
        child: Text(
          buttonText ?? language.ok,
          style: buttonTextStyle ?? _defaultButtonTextStyle,
        ),
      ),
    );
  }
}
