// common_widget/bottom_sheet/app_bottom_sheets.dart
import 'package:flutter/material.dart';

import 'package:flutter_base_ui/components/bottom_sheet/base_bottom_sheet.dart';

/// Displays a [BaseBottomSheet] locked to [BaseBottomSheetHeightMode.fullScreen].
///
/// This sheet expands to `maxHeightFraction` (default 90%) of the screen.
/// All other parameters are passed through to [showBaseBottomSheet].
Future<T?> showFullScreenBottomSheet<T>({
  required BuildContext context,
  required Widget child,
  BaseBottomSheetType sheetType = BaseBottomSheetType.dismissible,
  String? title,
  Widget? bottomAction,
  EdgeInsetsGeometry? contentPadding,
  double maxHeightFraction = 0.9, // Only applies to this mode
  Color? barrierColor,
}) {
  return showBaseBottomSheet<T>(
    context: context,
    sheetType: sheetType,
    title: title,
    child: child,
    bottomAction: bottomAction,
    contentPadding: contentPadding,
    maxHeightFraction: maxHeightFraction,
    barrierColor: barrierColor,
  );
}

/// Displays a [BaseBottomSheet] locked to [BaseBottomSheetHeightMode.halfScreen].
///
/// This sheet expands to 50% of the screen (Flutter's default modal height).
/// All other parameters are passed through to [showBaseBottomSheet].
Future<T?> showHalfScreenBottomSheet<T>({
  required BuildContext context,
  required Widget child,
  BaseBottomSheetType sheetType = BaseBottomSheetType.dismissible,
  String? title,
  Widget? bottomAction,
  EdgeInsetsGeometry? contentPadding,
  Color? barrierColor,
}) {
  return showBaseBottomSheet<T>(
    context: context,
    // Height mode is locked for this function
    heightMode: BaseBottomSheetHeightMode.halfScreen,
    sheetType: sheetType,
    title: title,
    child: child,
    bottomAction: bottomAction,
    contentPadding: contentPadding,
    barrierColor: barrierColor,
    // maxHeightFraction is ignored by base sheet in this mode
  );
}

/// Displays a [BaseBottomSheet] locked to [BaseBottomSheetHeightMode.dynamic].
///
/// This sheet's height wraps its content.
/// All other parameters are passed through to [showBaseBottomSheet].
Future<T?> showDynamicBottomSheet<T>({
  required BuildContext context,
  required Widget child,
  BaseBottomSheetType sheetType = BaseBottomSheetType.dismissible,
  String? title,
  Widget? bottomAction,
  EdgeInsetsGeometry? contentPadding,
  Color? barrierColor,
}) {
  return showBaseBottomSheet<T>(
    context: context,
    // Height mode is locked for this function
    heightMode: BaseBottomSheetHeightMode.dynamic,
    sheetType: sheetType,
    title: title,
    child: child,
    bottomAction: bottomAction,
    contentPadding: contentPadding,
    barrierColor: barrierColor,
    // maxHeightFraction is ignored by base sheet in this mode
  );
}
