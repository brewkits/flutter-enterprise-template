import 'package:flutter/cupertino.dart';
import 'package:flutter_base_ui/theme/text_theme.dart';

/// Action item for BottomDialog
class BottomDialogActionItem<T> {
  const BottomDialogActionItem({
    required this.text,
    required this.value,
    this.isDestructive = false,
  });
  final String text;
  final T value;
  final bool isDestructive;
}

/// iOS-style action sheet with customizable options
///
/// Design: Bottom sheet style with:
/// - Optional message text at top
/// - One or more action buttons
/// - Cancel button (blue text)
/// - Buttons are stacked vertically
///
/// Usage:
/// ```dart
/// // Multiple actions (e.g., image picker)
/// final source = await BottomDialog.show<ImagePickSource>(
///   context: context,
///   actions: [
///     BottomDialogActionItem(text: 'Take Photo', value: ImagePickSource.camera),
///     BottomDialogActionItem(text: 'Choose from Library', value: ImagePickSource.gallery),
///   ],
///   cancelText: 'Cancel',
/// );
///
/// // Single confirmation (e.g., delete)
/// final confirmed = await BottomDialog.show<bool>(
///   context: context,
///   message: 'Are you sure you want to delete this item?',
///   actions: [
///     BottomDialogActionItem(text: 'Delete', value: true, isDestructive: true),
///   ],
///   cancelText: 'Cancel',
/// );
/// ```
class BottomDialog<T> extends StatelessWidget {
  const BottomDialog({
    required this.actions,
    required this.cancelText,
    super.key,
    this.message,
  });
  final String? message;
  final List<BottomDialogActionItem<T>> actions;
  final String cancelText;

  /// Helper method to show the action sheet and return the selected value
  static Future<T?> show<T>({
    required BuildContext context,
    required List<BottomDialogActionItem<T>> actions,
    required String cancelText,
    String? message,
  }) {
    return showCupertinoModalPopup<T>(
      context: context,
      builder: (context) => BottomDialog<T>(
        message: message,
        actions: actions,
        cancelText: cancelText,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoActionSheet(
      message: message != null
          ? Text(
              message!,
              style: textContentBody.textSecondaryColor,
              textAlign: TextAlign.center,
            )
          : null,
      actions: actions.map((action) {
        return CupertinoActionSheetAction(
          onPressed: () => Navigator.of(context).pop(action.value),
          isDestructiveAction: action.isDestructive,
          child: Text(
            action.text,
            style: action.isDestructive
                ? textContentBody.utilityNegativeColor
                : textContentBody.buttonPrimaryColor,
          ),
        );
      }).toList(),
      cancelButton: CupertinoActionSheetAction(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(
          cancelText,
          style: textContentBodyEmphasized.buttonPrimaryColor,
        ),
      ),
    );
  }
}
