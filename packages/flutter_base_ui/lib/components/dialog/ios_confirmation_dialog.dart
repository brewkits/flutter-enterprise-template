import 'package:flutter/cupertino.dart';
import 'package:flutter_base_core/utils/extension/size_extension.dart';
import 'package:flutter_base_ui/theme/text_theme.dart';

/// iOS-style confirmation dialog with message and two action buttons.
///
/// Design: Bottom sheet style with:
/// - Message text at top
/// - Destructive action button (red text)
/// - Cancel button (blue text)
/// - Buttons are stacked vertically
class IosConfirmationDialog extends StatelessWidget {
  const IosConfirmationDialog({
    required this.message,
    required this.confirmText,
    required this.cancelText,
    super.key,
    this.onConfirm,
    this.onCancel,
  });
  final String message;
  final String confirmText;
  final String cancelText;
  final VoidCallback? onConfirm;
  final VoidCallback? onCancel;

  /// Helper method to show the dialog and return the result
  static Future<bool?> show({
    required BuildContext context,
    required String message,
    required String confirmText,
    required String cancelText,
  }) {
    return showCupertinoModalPopup<bool>(
      context: context,
      builder: (context) => IosConfirmationDialog(
        message: message,
        confirmText: confirmText,
        cancelText: cancelText,
        onConfirm: () => Navigator.of(context).pop(true),
        onCancel: () => Navigator.of(context).pop(false),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoActionSheet(
      message: Padding(
        padding: EdgeInsets.symmetric(vertical: 8.hs),
        child: Text(
          message,
          style: textContentBody.textSecondaryColor,
          textAlign: TextAlign.center,
        ),
      ),
      actions: [
        CupertinoActionSheetAction(
          onPressed: onConfirm ?? () => Navigator.of(context).pop(true),
          isDestructiveAction: true,
          child: Text(confirmText, style: textContentBody.utilityNegativeColor),
        ),
      ],
      cancelButton: CupertinoActionSheetAction(
        onPressed: onCancel ?? () => Navigator.of(context).pop(false),
        child: Text(cancelText, style: textContentBody.buttonPrimaryColor),
      ),
    );
  }
}
