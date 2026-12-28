import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_core/utils/extension/size_extension.dart';
import 'package:flutter_base_ui/theme/text_theme.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';

class ErrorView extends StatelessWidget {
  const ErrorView({
    required this.title,
    required this.message,
    super.key,
    this.onRetry,
    this.retryButtonText,
    this.icon,
    this.iconSize,
  });
  final String title;
  final String message;
  final VoidCallback? onRetry;
  final String? retryButtonText;
  final IconData? icon;
  final double? iconSize;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Error: $title. $message',
      liveRegion: true,
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(24.ws),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Icon — decorative, excluded from semantics tree
              ExcludeSemantics(
                child: Icon(
                  icon ?? Icons.warning_rounded,
                  size: iconSize ?? 124,
                ),
              ),


            SizedBox(height: 20.hs),

            // Title
            Text(
              title,
              style: textHeadingH2.copyWith(
                color: context.theme.textPrimaryTextColor,
              ),
            ),

            SizedBox(height: 16.hs),

            // Message
            Text(
              message.isNotEmpty ? message : '-',
              textAlign: TextAlign.center,
              style: textContentCaption.copyWith(
                color: context.theme.textSecondaryTextColor,
                height: 1.5,
              ),
            ),

            SizedBox(height: 20.hs),

            // Retry Button
            if (onRetry != null)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: onRetry,
                  style: OutlinedButton.styleFrom(
                    padding: EdgeInsets.symmetric(vertical: 16.hs),
                    side: const BorderSide(width: 2),
                    shape: RoundedRectangleBorder(borderRadius: 8.borderRadius),
                  ),
                  child: Text(
                    retryButtonText ?? language.retry,
                    style: textContentBodyEmphasized.copyWith(
                      color: context.theme.textPrimaryTextColor,
                    ),
                  ),
                ),
              ),

            SizedBox(height: 200.hs),
          ],
        ),
      ),
    ));
  }
}
