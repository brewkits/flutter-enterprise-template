import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_core/utils/extension/size_extension.dart';
import 'package:flutter_base_ui/components/primary_button.dart';
import 'package:flutter_base_ui/theme/text_theme.dart';

class ErrorViewWidget extends StatelessWidget {
  const ErrorViewWidget({
    required this.message,
    required this.onRetry,
    super.key,
  });
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 20.ws),
      alignment: Alignment(0, -0.25.ws),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(message, style: textContentTitle),
          SizedBox(height: 16.ws),
          PrimaryButton(
            width: 120.ws,
            onPressed: onRetry,
            title: language.retry,
          ),
        ],
      ),
    );
  }
}
